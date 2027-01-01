-- Loads addons' files as the game would (their TOC's order, dependencies
-- first) against a stand-in for the WoW API, then fires ADDON_LOADED,
-- PLAYER_LOGIN and PLAYER_ENTERING_WORLD, and runs any extra checks; every
-- error said with where it happened. Catches a module reaching for another
-- that isn't loaded, a nil at load time, a login callback that fails.
-- Not a test of what the addons do: the API answers anything with a stub.
--
-- Usage (from the repo's root):
--   luajit tools/loadcheck.lua ImprovedForever ImprovedForever_Wheel ...
--   luajit tools/loadcheck.lua all        every folder with a TOC
--   luajit tools/loadcheck.lua each       core + each module alone, then all
local ROOT = "./"
-- "bare" as the first argument: without the stand-in for QuestieDB (STAND_IN)
local BARE = (...) == "bare"

---------------------------------------------------------------------------
-- Stubs: indexable, callable, anything they're asked returns another
---------------------------------------------------------------------------
local Stub
local stubMeta = {}
stubMeta.__index = function(t, k)
    local s = Stub()
    rawset(t, k, s)
    return s
end
stubMeta.__call = function() return Stub() end
stubMeta.__concat = function(a, b)
    return (type(a) == "table" and "" or tostring(a)) .. (type(b) == "table" and "" or tostring(b))
end
for _, op in ipairs({ "__add", "__sub", "__mul", "__div", "__mod", "__pow", "__unm" }) do
    stubMeta[op] = function() return 0 end
end
stubMeta.__len = function() return 0 end
function Stub() return setmetatable({}, stubMeta) end

-- Frames: their scripts and events kept, the rest stubs
local frames = {}
local frameMeta = {}
local Frame
-- (an unknown field: a method returning a frame, or a field to index)
local memberMeta = {}
for k, v in pairs(stubMeta) do memberMeta[k] = v end
memberMeta.__call = function() return nil end
frameMeta.__index = function(t, k)
    local m = rawget(frameMeta, k)
    if m then return m end
    -- (the stand-in's own fields: unset)
    if type(k) == "string" and k:sub(1, 2) == "__" then return nil end
    -- (the item a button of ours holds: unset on an empty one)
    if k == "itemID" or k == "link" then return nil end
    local s = setmetatable({}, memberMeta)
    rawset(t, k, s)
    return s
end
function frameMeta.SetScript(self, name, fn) self.__scripts[name] = fn end
function frameMeta.HookScript(self, name, fn)
    local old = self.__scripts[name]
    self.__scripts[name] = old and function(...) old(...) fn(...) end or fn
end
function frameMeta.GetScript(self, name) return self.__scripts[name] end
function frameMeta.RegisterEvent(self, e) self.__events[e] = true end
function frameMeta.UnregisterEvent(self, e) self.__events[e] = nil end
function frameMeta.RegisterUnitEvent(self, e) self.__events[e] = true end
function frameMeta.IsEventRegistered(self, e) return self.__events[e] == true end
function frameMeta.Show(self) self.__shown = true end
function frameMeta.Hide(self)
    self.__shown = false
    for _, g in ipairs(rawget(self, "__groups") or {}) do g.__playing = false end
end
function frameMeta.SetShown(self, on) self.__shown = on and true or false end
function frameMeta.IsShown(self) return self.__shown end
function frameMeta.IsVisible(self)
    local parent = self.__parent
    return self.__shown and (getmetatable(parent) ~= frameMeta or parent:IsVisible())
end
function frameMeta.GetWidth(self) return self.__w or 100 end
function frameMeta.GetHeight(self) return self.__h or 20 end
function frameMeta.SetWidth(self, w) self.__w = w end
function frameMeta.SetHeight(self, h) self.__h = h end
function frameMeta.SetSize(self, w, h) self.__w, self.__h = w, h end
function frameMeta.GetSize(self) return self.__w or 100, self.__h or 20 end
function frameMeta.GetVerticalScroll(self) return self.__scroll or 0 end
function frameMeta.SetVerticalScroll(self, v) self.__scroll = v end
function frameMeta.GetVerticalScrollRange() return 0 end
function frameMeta.GetStringWidth() return 50 end
function frameMeta.GetStringHeight() return 14 end
function frameMeta.GetTextWidth() return 50 end
function frameMeta.GetFontString(self) return self end
function frameMeta.GetText(self) return self.__text end
function frameMeta.SetText(self, t) self.__text = t end
function frameMeta.GetName(self) return self.__name end
function frameMeta.GetParent(self) return self.__parent end
function frameMeta.GetLeft() return 0 end
-- (a bag frame's item buttons: none)
function frameMeta.EnumerateValidItems() return function() end end
function frameMeta.GetRight() return 100 end
function frameMeta.GetTop() return 100 end
function frameMeta.GetBottom() return 0 end
function frameMeta.GetCenter() return 50, 50 end
function frameMeta.GetScale() return 1 end
function frameMeta.GetEffectiveScale() return 1 end
function frameMeta.GetAlpha() return 1 end
function frameMeta.GetFrameLevel() return 1 end
function frameMeta.GetNumPoints() return 0 end
-- (the points set, one per anchor name, for the checks that read where a row sits: GetPoint(i) -> point, relative, relativePoint, x, y)
function frameMeta.SetPoint(self, point, relative, relativePoint, x, y)
    if type(relative) == "number" then relative, relativePoint, x, y = nil, nil, relative, relativePoint end
    local pts = rawget(self, "__pts") or {}
    rawset(self, "__pts", pts)
    for _, p in ipairs(pts) do
        if p[1] == point then p[2], p[3], p[4], p[5] = relative, relativePoint, x or 0, y or 0 return end
    end
    pts[#pts + 1] = { point, relative, relativePoint, x or 0, y or 0 }
end
function frameMeta.ClearAllPoints(self) rawset(self, "__pts", nil) end
function frameMeta.GetPoint(self, i)
    local p = (rawget(self, "__pts") or {})[i or 1]
    if p then return unpack(p, 1, 5) end
end
function frameMeta.GetObjectType() return "Frame" end
function frameMeta.IsObjectType() return true end
function frameMeta.IsMouseOver() return false end
function frameMeta.IsForbidden() return false end
function frameMeta.GetAttribute(self, k) return self.__attr[k] end
function frameMeta.SetAttribute(self, k, v) self.__attr[k] = v end
function frameMeta.GetValue() return 0 end
function frameMeta.GetMinMaxValues() return 0, 1 end
function frameMeta.GetFont() return "Fonts\\FRIZQT__.TTF", 12, "" end
function frameMeta.GetNumChildren() return 0 end
function frameMeta.GetChildren() return end
function frameMeta.GetRegions() return end
function frameMeta.CreateTexture(self) return Frame(nil, self) end
function frameMeta.CreateFontString(self) return Frame(nil, self) end
function frameMeta.CreateMaskTexture(self) return Frame(nil, self) end
function frameMeta.CreateLine(self) return Frame(nil, self) end
-- (animation groups play and stop; hiding a region stops those playing on it, its own and the
-- ones aimed at it, as in game)
local function PlaysOn(region, group)
    local list = rawget(region, "__groups") or {}
    rawset(region, "__groups", list)
    list[#list + 1] = group
end
function frameMeta.CreateAnimationGroup(self)
    local g = Frame(nil, self)
    PlaysOn(self, g)
    return g
end
function frameMeta.SetTarget(self, region) PlaysOn(region, self.__parent) end
function frameMeta.Play(self) self.__playing = true end
function frameMeta.Stop(self) self.__playing = false end
function frameMeta.IsPlaying(self) return self.__playing == true end
function frameMeta.CreateAnimation(self)
    local a = Frame(nil, self)
    self.__anim = self.__anim or a
    return a
end
function frameMeta.GetAnimations(self) return self.__anim end

frameMeta.__call = function() return nil end

function Frame(name, parent)
    local f = setmetatable({ __scripts = {}, __events = {}, __attr = {}, __name = name, __parent = parent,
        __shown = true }, frameMeta)
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end

---------------------------------------------------------------------------
-- The API: what the addons read at load time, given real-ish answers
---------------------------------------------------------------------------
local env = _G
setmetatable(env, { __index = function(_, k)
    -- (our own globals and saved variables, QuestieDB: nil until set)
    if type(k) == "string" and (k:find("^ImprovedForever") or k:find("^Questie") or k:find("LibQuestieDB$")) then
        return nil
    end
    -- (other clients' APIs Forever doesn't have)
    if k == "WatchFrame" or k == "ShiftQuestWatches" or k == "GetSuperTrackedQuestID" then return nil end
    -- (the game's global strings: ITEM_MIN_LEVEL = "Requires Level %d"...)
    if type(k) == "string" and (k:find("^NUM_") or k:find("^MAX_")) then return 4 end
    if type(k) == "string" and k:find("^[A-Z][A-Z0-9_]+$") then
        rawset(env, k, k .. " %d")
        return k .. " %d"
    end
    -- (an unknown global: a frame, also callable as a function answering
    -- nil, as the game's are frames, tables or functions)
    local s = Frame(k)
    rawset(env, k, s)
    return s
end })

UIParent = Frame("UIParent")
WorldFrame = Frame("WorldFrame")
Minimap = Frame("Minimap")
GameTooltip = Frame("GameTooltip")
ItemRefTooltip = Frame("ItemRefTooltip")
function CreateFrame(_, name, parent) return Frame(name, parent) end
function CreateFont(name) return Frame(name) end
function GetTime() return 1000 end
function time(t) return os.time(t) end
date = os.date
function GetServerTime() return os.time() end
function InCombatLockdown() return false end
function IsKeyDown() return false end
function GetCVar() return "1" end
function GetCVarBool() return false end
function SetCVar() end
function GetLocale() return "enUS" end
LOOT_ITEM_SELF, LOOT_ITEM_PUSHED_SELF, LOOT_ITEM_CREATED_SELF = "You receive loot: %s.", "You receive item: %s.", "You create: %s."
function GetRealmName() return "Realm" end
-- (numbered as the German client's "%1$d Platz %2$s")
CONTAINER_SLOTS = "%1$d Slot %2$s"
-- (German: read into patterns as the modules load)
ERR_QUEST_OBJECTIVE_COMPLETE_S, LOOT_ITEM_PUSHED_SELF_MULTIPLE = "%s (Abgeschlossen)", "Ihr erhaltet Gegenstände: %sx%d"
SPELL_TIME_REMAINING_MIN = "Noch %d |4Minute:Minuten;"
function UnitName() return "Player", "Realm" end
function UnitLevel() return 60 end
function UnitClass() return "Mage", "MAGE", 8 end
function UnitRace() return "Human", "Human" end
function UnitFactionGroup() return "Alliance" end
function UnitGUID() return "Player-1-0001" end
function UnitExists() return true end
function GetScreenWidth() return 1920 end
function GetScreenHeight() return 1080 end
function GetBuildInfo() return "1.15.0", "1", "Oct 1 2026", 11500 end
function GetAddOnMetadata() return "0.3.0" end
function IsAddOnLoaded() return false end
function GetNumMacros() return 0, 0 end
function GetMacroInfo() return nil end
function GetBindingKey() return nil end
function GetItemInfo() return nil end
function GetInventoryItemID() return nil end
INVSLOT_AMMO, INVSLOT_LAST_EQUIPPED = 0, 19
function GetNumSpellTabs() return 0 end
function GetMoney() return 0 end
-- (the calls the ledger's sources hook, there for the hooks to attach to)
for _, name in ipairs({ "BuybackItem", "BuyMerchantItem", "RepairAllItems", "TakeTaxiNode", "DepositGuildBankMoney",
    "WithdrawGuildBankMoney", "TakeInboxMoney", "TakeInboxItem", "AutoLootMailItem", "SendMail" }) do
    _G[name] = function() end
end
for _, name in ipairs({ "PostItem", "PostCommodity", "ConfirmPostItem", "ConfirmPostCommodity", "CancelAuction", "PlaceBid",
    "ConfirmCommoditiesPurchase" }) do
    rawset(C_AuctionHouse, name, function() end)
end
function PlaySound() end
-- (hooks on a table's function kept, for the checks to call them as the game would, and run
-- after a function the table has itself; a hook on a global function runs after it)
local tableHooks = {}
local hookedFns = {}
function hooksecurefunc(t, name, fn)
    local target, key, hook = _G, t, name
    if type(t) == "table" and fn then
        tableHooks[#tableHooks + 1] = { name = name, fn = fn }
        if type(rawget(t, name)) ~= "function" then return end
        target, key, hook = t, name, fn
    elseif type(t) ~= "string" then
        return
    end
    local orig = target[key]
    local hooked = function(...)
        local r = { orig(...) }
        hook(...)
        return unpack(r)
    end
    hookedFns[hooked] = true
    rawset(target, key, hooked)
end
-- (UISpecialFrames: a game window, one of another addon's, one of ours; an
-- entry an addon put there is tainted by it)
-- (and a game frame another addon listed: its entry tainted, its global not)
UISpecialFrames = { "GameSpecialWindow", "OtherAddonWindow", "ImprovedForeverSpecialWindow", "GameFrameListedByAddon" }
local specialBy = { [2] = "OtherAddon", [3] = "ImprovedForever_Wiki", [4] = "OtherAddon" }
local addonGlobals = { OtherAddonWindow = true, ImprovedForeverSpecialWindow = true }
for _, name in ipairs(UISpecialFrames) do Frame(name) end
function issecurevariable(t, key)
    if t == UISpecialFrames and specialBy[key] then return false, specialBy[key] end
    if type(t) == "string" and addonGlobals[t] then return false, "OtherAddon" end
    return true
end
function securecall(fn, ...) return fn(...) end
function SetOverrideBinding() end
function SetOverrideBindingClick() end
function ClearOverrideBindings() end
function RegisterStateDriver() end
function UnregisterStateDriver() end
function GetCoinTextureString(c) return tostring(c) end
function debugprofilestop() return 0 end
NUM_BAG_SLOTS = 4
MAX_ACCOUNT_MACROS = 120
SOUNDKIT = setmetatable({}, { __index = function() return 1 end })
-- (an error an addon caught and handed on: a failure here)
function geterrorhandler() return function(e) error(e, 0) end end
ITEM_QUALITY_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, hex = "|cffffffff" } end })
RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff" } end })
SlashCmdList = {}
-- (the item tooltips' post calls, for the checks to run)
local tooltipPostCalls = {}
TooltipDataProcessor = { AddTooltipPostCall = function(_, fn) tooltipPostCalls[#tooltipPostCalls + 1] = fn end }
Enum = Stub()
Settings = Stub()
-- (the game's ticker refuses a hooked function as its callback)
C_Timer = { After = function() end, NewTimer = function() return Stub() end, NewTicker = function(_, fn)
    if hookedFns[fn] then error("C_Timer.NewTicker: a hooked function as the callback", 2) end
    return Stub()
end }
C_Container = { GetContainerNumSlots = function() return 0 end, GetContainerItemID = function() return nil end,
    GetContainerItemInfo = function() return nil end, UseContainerItem = function() end, GetContainerNumFreeSlots = function() return 0, 0 end }
function GetContainerNumSlots() return 0 end
C_BarberShop = { ApplyCustomizationChoices = function() end, GetCurrentCost = function() return 0 end }
C_QuestLog = { GetNumQuestWatches = function() return 0 end, GetNumQuestLogEntries = function() return 0, 0 end,
    GetQuestIDForQuestWatchIndex = function() return nil end, AddQuestWatch = function() end,
    GetLogIndexForQuestID = function() return nil end, GetDistanceSqToQuest = function() return nil end,
    GetInfo = function() return nil end, IsComplete = function() return false end }
function GetNumQuestLeaderBoards() return 0 end
function GetNumQuestWatches() return 0 end
C_Minimap = { GetNumTrackingTypes = function() return 0 end, GetTrackingInfo = function() return nil end,
    SetTracking = function() end }
C_Texture = { GetAtlasInfo = function(name)
    -- (the square minimap's frame reads its two atlases' sizes and texture coordinates)
    if type(name) == "string" and name:find("^UI%-HUD%-Minimap%-Frame") then
        return { file = "x", width = 506, height = 506, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 }
    end
    return nil
end }
C_CVar = { GetCVar = function() return "1" end, GetCVarBool = function() return false end, SetCVar = function() end }
C_DamageMeter = { GetAvailableCombatSessions = function() return {} end }
C_AddOns = { IsAddOnLoaded = function() return false end, GetAddOnMetadata = function() return "0.3.0" end,
    GetNumAddOns = function() return 0 end }
C_GamePad = { IsEnabled = function() return true end, GetActiveDeviceID = function() return 1 end,
    GetDeviceMappedState = function() return nil end, GetDeviceRawState = function() return nil end,
    GetCombinedDeviceID = function() return 1 end, GetPowerLevel = function() return nil end,
    SetVibration = function() end, StopVibration = function() end, ButtonIndexToBinding = function() return nil end }

-- Lua helpers the game adds
function strsplit(sep, s, n)
    local out, i = {}, 1
    s = tostring(s or "")
    while true do
        local a, b = s:find(sep, i, true)
        if not a or (n and #out == n - 1) then out[#out + 1] = s:sub(i) break end
        out[#out + 1] = s:sub(i, a - 1)
        i = b + 1
    end
    return unpack(out)
end
function strtrim(s) return (tostring(s or ""):gsub("^%s+", ""):gsub("%s+$", "")) end
function strjoin(sep, ...) return table.concat({ ... }, sep) end
function strlower(s) return s:lower() end
function strupper(s) return s:upper() end
function strmatch(s, p) return s:match(p) end
function strfind(...) return string.find(...) end
function strsub(...) return string.sub(...) end
function strlen(s) return #s end
function strrep(...) return string.rep(...) end
function gsub(...) return string.gsub(...) end
format = string.format
tinsert, tremove, tconcat, sort = table.insert, table.remove, table.concat, table.sort
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
table.wipe = wipe
function tContains(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
function CopyTable(t) local c = {} for k, v in pairs(t) do c[k] = type(v) == "table" and CopyTable(v) or v end return c end
function Mixin(o, ...) for _, m in ipairs({ ... }) do for k, v in pairs(m) do o[k] = v end end return o end
function CreateFromMixins(...) return Mixin({}, ...) end
function Clamp(v, a, b) return math.min(math.max(v, a), b) end
floor, ceil, abs, max, min, sqrt = math.floor, math.ceil, math.abs, math.max, math.min, math.sqrt
mod = math.fmod
bit = bit or require("bit")

---------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------
local failures = 0
local function report(where, err)
    failures = failures + 1
    -- (the traceback's lines in the addons only)
    local lines = {}
    for line in tostring(err):gmatch("[^\n]+") do
        -- (a check's own failure: its place in this file cut, its message kept)
        line = line:gsub("^%S*loadcheck%.lua:%d+: ", "")
        if not line:find("loadcheck.lua") and not line:find("%[C%]") and line ~= "stack traceback:" then
            lines[#lines + 1] = line
        end
    end
    print("  ERROR " .. where .. ": " .. table.concat(lines, "\n      "))
end

---------------------------------------------------------------------------
-- QuestieDB: a stand-in with its habits (0 for a missing number, "" for a
-- missing text), a few rows of its Forever data
---------------------------------------------------------------------------
local ZERO = { startQuest = 1, rank = 1, zoneID = 1, minLevel = 1, maxLevel = 1, sourceItemId = 1,
    questLevel = 1, zoneOrSort = 1, requiredLevel = 1, requiredRaces = 1, requiredClasses = 1,
    nextQuestInChain = 1 }
local TEXT = { name = 1, subName = 1, friendlyToFaction = 1 }
local function Entity(rows)
    local e = {}
    function e.Get(id, key)
        local r = rows[id]
        if not r then return nil end
        local v = r[key]
        if v == nil then
            if ZERO[key] then return 0 end
            if TEXT[key] then return "" end
        end
        return v
    end
    function e.GetAll(id, keys)
        if not rows[id] then return nil end
        local out = { n = #keys }
        for i, key in ipairs(keys) do out[i] = e.Get(id, key) end
        return out
    end
    function e.GetAllIds()
        local ids = {}
        for id in pairs(rows) do ids[#ids + 1] = id end
        table.sort(ids)
        return ids
    end
    function e.IdsByName(name)
        local ids = {}
        for _, id in ipairs(e.GetAllIds()) do
            if rows[id].name == name then ids[#ids + 1] = id end
        end
        return #ids > 0 and ids or nil
    end
    function e.GetRaw(id, key)
        local r = rows[id]
        return r and (key == "name" and r.raw or r[key])
    end
    return e
end
local STAND_IN
do
    local inside = { [718] = { { -1, -1 } } }
    STAND_IN = {
        Item = Entity({}), Object = Entity({}), Quest = Entity({}),
        Npc = Entity({
            [240] = { name = "Marshal Dughan", minLevel = 25, maxLevel = 25, zoneID = 12, friendlyToFaction = "A",
                spawns = { [12] = { { 42.1, 65.9 } } } },
            [471] = { name = "Mother Fang", minLevel = 7, maxLevel = 10, rank = 4, zoneID = 12,
                spawns = { [12] = { { 62.1, 48 } } } },
            [3636] = { name = "Deviate Ravager", minLevel = 18, maxLevel = 19, rank = 1, zoneID = 718, spawns = inside },
            [3654] = { name = "Mutanus the Devourer", minLevel = 22, maxLevel = 22, rank = 1, zoneID = 718, spawns = inside },
            [3669] = { name = "Lord Cobrahn", minLevel = 20, maxLevel = 20, rank = 1, zoneID = 718, spawns = inside },
        }),
        Support = { Get = function() return { private = { areaIdToUiMapId = "return { [12] = 1429 }" } } end },
    }
end
if not BARE then rawset(_G, "GetLibQuestieDB", function() return STAND_IN end) end

local function readToc(folder)
    local fh = io.open(ROOT .. folder .. "/" .. folder .. ".toc")
    if not fh then return nil end
    local toc = { files = {}, deps = {}, opt = {} }
    for line in fh:lines() do
        line = line:gsub("\r", "")
        local tag, value = line:match("^##%s*([%w%-]+):%s*(.-)%s*$")
        if tag == "Dependencies" or tag == "RequiredDeps" then
            for d in value:gmatch("[^,%s]+") do toc.deps[#toc.deps + 1] = d end
        elseif tag == "OptionalDeps" then
            for d in value:gmatch("[^,%s]+") do toc.opt[#toc.opt + 1] = d end
        elseif not line:match("^#") and line:match("%S") then
            toc.files[#toc.files + 1] = line:match("^%s*(.-)%s*$")
        end
    end
    fh:close()
    return toc
end

local function loadAddon(folder, loaded, wanted)
    if loaded[folder] then return true end
    local toc = readToc(folder)
    if not toc then return false end
    loaded[folder] = "loading"
    for _, d in ipairs(toc.deps) do
        -- (one of ours that is gone (a removed module): the game would not load this one)
        if d:match("^ImprovedForever") and not readToc(d) then report(folder .. ".toc", "depends on " .. d .. ", which is gone") end
        -- (another author's addon (Spoken): not in this repo, taken as
        -- there, the API stub standing in for it)
        if readToc(d) and (not wanted[d] or not loadAddon(d, loaded, wanted)) then
            print("  " .. folder .. ": missing dependency " .. d .. " (not loaded)")
            loaded[folder] = nil
            return false
        end
    end
    for _, d in ipairs(toc.opt) do
        if wanted[d] then loadAddon(d, loaded, wanted) end
    end
    local private = {}
    for _, file in ipairs(toc.files) do
        if file:match("%.lua$") then
            local chunk, err = loadfile(ROOT .. folder .. "/" .. file)
            if not chunk then
                report(folder .. "/" .. file, err)
            else
                local ok, e = xpcall(function() return chunk(folder, private) end, debug.traceback)
                if not ok then report(folder .. "/" .. file, e) end
            end
        end
    end
    loaded[folder] = true
    loaded[#loaded + 1] = folder
    return true
end

local function fire(event, ...)
    local args = { ... }
    for _, f in ipairs(frames) do
        local fn = f.__scripts.OnEvent
        if fn and f.__events[event] then
            local ok, e = xpcall(function() fn(f, event, unpack(args)) end, debug.traceback)
            if not ok then report("event " .. event .. " (" .. tostring(f.__name) .. ")", e) end
        end
    end
end

local function run(folders, checks)
    -- (each one's required addons with it, as the game insists on them)
    local wanted = {}
    local function want(f)
        if wanted[f] then return end
        wanted[f] = true
        local toc = readToc(f)
        for _, d in ipairs(toc and toc.deps or {}) do
            if readToc(d) then
                want(d)
                table.insert(folders, 1, d)
            end
        end
    end
    for _, f in ipairs({ unpack(folders) }) do want(f) end
    local loaded = {}
    for _, f in ipairs(folders) do loadAddon(f, loaded, wanted) end
    for _, f in ipairs(loaded) do fire("ADDON_LOADED", f) end
    fire("VARIABLES_LOADED")
    fire("PLAYER_LOGIN")
    fire("PLAYER_ENTERING_WORLD", true, false)
    for _, check in ipairs(checks or {}) do
        local ok, e = xpcall(check.fn, debug.traceback)
        if not ok then report("check " .. check.name, e) end
    end
end

-- The folders with a TOC
local function allFolders()
    local list = {}
    local p = io.popen("ls -d " .. ROOT .. "ImprovedForever*/ 2>/dev/null")
    for line in p:lines() do
        local name = line:match("([^/]+)/?$")
        if name and readToc(name) then list[#list + 1] = name end
    end
    p:close()
    table.sort(list)
    return list
end

-- A local a function reaches, by the upvalues from it down
local function Up(fn, want, depth)
    for i = 1, 200 do
        local name, value = debug.getupvalue(fn, i)
        if not name then break end
        if name == want then return value end
        if type(value) == "function" and depth > 0 then
            local found = Up(value, want, depth - 1)
            if found then return found end
        end
    end
end

-- The Damage window's shown rows as text: a row's cells without their colours, "/" between them
-- (the empty ones at its end left out), a spell by its id; a space between the rows
local function DamageRows(rows)
    local got = {}
    for i, r in ipairs(rows) do
        if not r:IsShown() then break end
        local out = {}
        for c, t in ipairs(r.cells) do out[c] = t:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
        out[1] = rawget(r, "spell") or out[1]
        got[i] = table.concat(out, "/"):gsub("/+$", "")
    end
    return table.concat(got, " ")
end

-- The ledger's sources (S-230) driven as the game would: a purse that moves (Move fires PLAYER_MONEY),
-- events, the sources' hooks, and the bookings read back as "src;amount;item;qty".
-- body(r): r.Move(copper), r.Fire(event, ...), r.Hook(name, ...), r.Flat(), r.Drain(), r.set = stubbed API values
local function LedgerRig(body)
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Ledger) then return end
    local L = IF.Ledger
    local saved = {}
    local function Set(t, k, v)
        saved[#saved + 1] = { t, k, rawget(t, k) }
        rawset(t, k, v)
    end
    local wasLedger, wasChars, wasAfter = IF.db.ledger, IF.db.charSkills, C_Timer.After
    local r = { money = 10000, now = 5000, me = "Player", npc = nil, letters = {}, zone = 12, cost = {} }
    local ok, e = pcall(function()
        local onEvent, frame
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnEvent
            if f.__events.PLAYER_MONEY and fn and Up(fn, "EVENTS", 0) then onEvent, frame = fn, f end
        end
        assert(onEvent, "the sources listen to PLAYER_MONEY")
        -- (the last hook registered for a name)
        local hooks = {}
        -- (the auction calls: the core's hook is the first, the Auction module hooks the same names after it)
        local ours = { PostItem = 1, PostCommodity = 1, ConfirmPostItem = 1, ConfirmPostCommodity = 1, CancelAuction = 1 }
        for _, h in ipairs(tableHooks) do
            if not (ours[h.name] and hooks[h.name]) then hooks[h.name] = h.fn end
        end
        IF.db.ledger = nil
        IF.db.charSkills = { ["Realm-Player"] = { full = "Player" }, ["Realm-Alt"] = { full = "Alt" }, ["Realm-Twin Smith"] = { full = "Twin Smith" } }
        C_Timer.After = function() end
        Set(_G, "GetMoney", function() return r.money end)
        Set(_G, "GetTime", function() return r.now end)
        r.time = 1700000000
        Set(_G, "time", function(t) if t then return os.time(t) end return r.time end)
        Set(_G, "UnitExists", function() return r.npc ~= nil end)
        Set(_G, "UnitFactionGroup", function() return r.faction or "Alliance" end)
        Set(_G, "GetInboxNumItems", function() return #r.letters end)
        Set(C_Item, "GetItemID", function(loc) return loc end)
        Set(C_Item, "GetItemNameByID", function(id) return r.itemNames and r.itemNames[id] end)
        Set(C_Item, "GetItemName", function(loc) return r.itemNames and r.itemNames[loc] end)
        Set(C_AuctionHouse, "CalculateItemDeposit", function() return r.deposit end)
        Set(C_AuctionHouse, "CalculateCommodityDeposit", function() return r.deposit end)
        Set(C_AuctionHouse, "GetCancelCost", function() return r.cancelCost or 0 end)
        Set(C_AuctionHouse, "GetOwnedAuctions", function() return r.owned or {} end)
        Set(C_AuctionHouse, "GetAuctionInfoByID", function() return r.auctionInfo end)
        Set(_G, "UnitName", function(u) if u == "NPC" then return r.npc end return r.me, "Realm" end)
        Set(_G, "GetUnitName", function(u) if u == "NPC" then return r.npc end return r.me end)
        Set(_G, "ERR_TRADE_COMPLETE", "Trade complete.")
        Set(_G, "InRepairMode", function() return r.repairMode end)
        Set(_G, "GetRepairAllCost", function() return r.repairCost or 0 end)
        Set(_G, "TaxiNodeCost", function() return r.taxiCost or 0 end)
        Set(_G, "GetBuybackItemInfo", function() return "n", "i", r.buybackPrice, r.buybackQty end)
        Set(_G, "GetBuybackItemLink", function() return "|Hitem:25:0|h[x]|h" end)
        Set(_G, "GetMerchantItemID", function() return r.merchantItem end)
        Set(_G, "GetMerchantItemInfo", function() return "n", "i", r.merchantPrice, r.merchantStack or 1 end)
        Set(_G, "GetInboxHeaderInfo", function(i)
            local l = r.letters[i] or {}
            return nil, nil, l.sender, nil, l.money or 0, l.cod or 0
        end)
        Set(_G, "GetInboxInvoiceInfo", function(i)
            local inv = (r.letters[i] or {}).invoice
            if inv then return unpack(inv) end
        end)
        Set(_G, "GetInboxItem", function() return "n", 99, "t", 2 end)
        Set(_G, "GetInboxItemLink", function() return "|Hitem:99:0|h[x]|h" end)
        Set(_G, "GetSendMailPrice", function() return r.postage or 0 end)
        Set(_G, "GetSendMailMoney", function() return r.gold or 0 end)
        Set(_G, "GetPlayerTradeMoney", function() return r.tradeMine or 0 end)
        Set(_G, "GetTargetTradeMoney", function() return r.tradeTheirs or 0 end)
        Set(C_Container, "GetContainerItemInfo", function() return r.bagItem end)
        Set(C_Item, "GetItemInfo", function() return nil, nil, nil, nil, nil, nil, nil, nil, nil, nil, r.sellPrice end)
        Set(C_Map, "GetBestMapForUnit", function() return r.zone end)
        Set(C_BarberShop, "GetCurrentCost", function() return r.barberCost end)
        function r.Fire(event, ...) onEvent(frame, event, ...) end
        function r.Move(money) r.money = money; r.Fire("PLAYER_MONEY") end
        function r.Hook(name, ...) assert(hooks[name], "the sources hook " .. name)(...) end
        function r.Drain() r.now = r.now + 100 end
        function r.Flat()
            local out = {}
            for _, s in ipairs(IF.db.ledger and IF.db.ledger.e or {}) do out[#out + 1] = s:match("^%d+;%d+;(.*)$") end
            return table.concat(out, " ")
        end
        function r.Clear() IF.db.ledger = nil; L.Reconcile() end
        -- (the purse starts known; hints of earlier checks are long gone)
        r.Move(r.money)
        r.Drain()
        r.Clear()
        body(r)
        for _, ev in ipairs({ "MERCHANT_CLOSED", "TRAINER_CLOSED", "TAXIMAP_CLOSED", "AUCTION_HOUSE_CLOSED", "MAIL_CLOSED" }) do
            r.Fire(ev)
        end
    end)
    for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
    IF.db.ledger, IF.db.charSkills, C_Timer.After = wasLedger, wasChars, wasAfter
    if not ok then error(e, 0) end
end

-- The NPC dialog's Tick (Immersion)
local function DialogTick()
    for _, f in ipairs(frames) do
        local fn = f.__scripts.OnUpdate
        local tick = fn and Up(fn, "Tick", 2)
        if tick then return tick end
    end
end

-- The auction item screen with its own clock and the server's calls recorded
-- (rig.calls: "SendSearchQuery", { "PlaceBid", id, price }, ...). Gear
-- (rig.rows = { { id, price, count, own } }) or, with commodity, goods by
-- the unit (price is the unit's). rig.restore() puts everything back.
local function AuctionRig(commodity)
    local IF = ImprovedForever
    local DT, BY, A, AH, CI = IF.AuctionDetail, IF.AuctionBuy, IF.Auction, C_AuctionHouse, C_Item
    local key = { itemID = commodity and -41 or -40, itemLevel = 0, itemSuffix = 0 }
    local rig = { now = 5000, calls = {}, rows = {}, bulks = {}, key = key, DT = DT, BY = BY, A = A, money = 1000000, left = 30 }
    local names = { "IsThrottledMessageSystemReady", "GetItemKeyInfo", "HasFullItemSearchResults",
        "GetNumItemSearchResults", "GetItemSearchResultInfo", "HasFullCommoditySearchResults",
        "GetNumCommoditySearchResults", "GetCommoditySearchResultInfo", "SendSearchQuery", "PlaceBid",
        "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase", "CancelCommoditiesPurchase",
        "GetQuoteDurationRemaining", "SearchForItemKeys", "GetBrowseResults" }
    local saved = {}
    for _, n in ipairs(names) do saved[n] = AH[n] end
    local function Record(name)
        return function(...) rig.calls[#rig.calls + 1] = { name, ... } end
    end
    for _, n in ipairs({ "SendSearchQuery", "PlaceBid", "StartCommoditiesPurchase", "ConfirmCommoditiesPurchase",
        "CancelCommoditiesPurchase" }) do
        AH[n] = Record(n)
    end
    AH.IsThrottledMessageSystemReady = function() return true end
    AH.GetQuoteDurationRemaining = function() return rig.left end
    AH.GetItemKeyInfo = function() return { isCommodity = commodity, itemName = "Test", quality = 1 } end
    AH.HasFullItemSearchResults = function() return true end
    AH.HasFullCommoditySearchResults = function() return true end
    AH.GetNumItemSearchResults = function() return #rig.rows end
    AH.GetNumCommoditySearchResults = AH.GetNumItemSearchResults
    AH.GetItemSearchResultInfo = function(_, i)
        local r = rig.rows[i]
        return { buyoutAmount = r[2], quantity = r[3] or 1, auctionID = r[1], itemKey = key, itemLink = r[4] }
    end
    AH.GetCommoditySearchResultInfo = function(_, i)
        local r = rig.rows[i]
        return { unitPrice = r[2], quantity = r[3] or 1, auctionID = r[1], numOwnerItems = r[4] or 0 }
    end
    -- (the goods' request: its keys kept; the house's browse answer is rig.browse)
    AH.SearchForItemKeys = function(keys) rig.bulks[#rig.bulks + 1] = keys end
    AH.GetBrowseResults = function() return rig.browse or {} end
    local was = { CI.GetItemInfo, rawget(_G, "GetMoney"), BY.IsShown, GetTime, A.IsOpen, IF.Input.Pad,
        BY.window.__shown, BY.tab, BY.armed, BY.detailFocus }
    CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, 100 end
    rawset(_G, "GetMoney", function() return rig.money end)
    BY.IsShown = function() return true end
    GetTime = function() return rig.now end
    A.IsOpen = function() return true end
    IF.Input.Pad = function() return true end
    BY.window:Show()
    BY.tab, BY.armed = "buy", false
    A.searchedAt = {}
    -- (the live refresh's poller, found by its upvalue)
    local poller
    for _, f in ipairs(frames) do
        local fn = f.__scripts.OnUpdate
        for i = 1, 20 do
            if fn and debug.getupvalue(fn, i) == "WatchTick" then poller = fn end
        end
    end
    assert(poller, "the live refresh's poller not found")
    function rig.poll() poller() end
    -- (the answer to the search sent last)
    function rig.answer()
        if commodity then fire("COMMODITY_SEARCH_RESULTS_UPDATED", key.itemID) else fire("ITEM_SEARCH_RESULTS_UPDATED", key) end
    end
    -- (what went to the server since: "SendSearchQuery PlaceBid:302:60 ...")
    function rig.sent()
        local out = {}
        for i, c in ipairs(rig.calls) do
            out[i] = c[1] == "SendSearchQuery" and "Search" or c[1] .. (c[2] and ":" .. c[2] or "") .. (c[3] and ":" .. c[3] or "")
        end
        rig.calls = {}
        return table.concat(out, " ")
    end
    function rig.open(qty)
        DT.OpenResult({ itemKey = key }, qty)
        rig.answer()
        rig.now = rig.now + 10
        rig.calls = {}
        return DT.Get()
    end
    function rig.restore()
        DT.Close(true)
        for _, n in ipairs(names) do AH[n] = saved[n] end
        CI.GetItemInfo, GetMoney, BY.IsShown, GetTime, A.IsOpen, IF.Input.Pad = unpack(was, 1, 6)
        BY.window.__shown, BY.tab, BY.armed, BY.detailFocus = unpack(was, 7, 10)
        fire("AUCTION_HOUSE_CLOSED")
        IF.Auction.Store().items[key.itemID] = nil
    end
    return rig
end

-- After loading: open each panel the modules give (what a player does first)
local CHECKS = {
    -- (no OnUpdate runs while idle: the tour's and the R3 slot's drivers are hidden after login;
    -- the breath's is shown by its login event, then hides itself on its first tick)
    { name = "idle drivers are hidden", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN = IF and IF.Interface
        if IN and IN.Onboarding and IN.Onboarding.driver:IsShown() then error("the tour's driver runs idle") end
        if IF and IF.RecentSlot and IF.RecentSlot.dirtyWatch:IsShown() then error("the R3 slot's watch runs idle") end
        local driver = IN and IN.Breath and IN.Breath.driver
        if not driver then return end
        local saved = {}
        local stubs = { IsSwimming = function() return false end, IsSubmerged = function() return false end,
            GetMirrorTimerInfo = function() end }
        for k, v in pairs(stubs) do saved[k] = rawget(_G, k) rawset(_G, k, v) end
        local ok, err = pcall(driver.__scripts.OnUpdate, driver, 1)
        for k, v in pairs(saved) do rawset(_G, k, v) end
        if not ok then error(err, 0) end
        if driver:IsShown() then error("the breath's driver runs with no breath") end
    end },
    -- (a stand-in of Spoken's queue: an option picked in the gossip window
    -- stops the last page's line, closing it every line of the NPC's)
    { name = "npc dialog: gossip stops Spoken's lines", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.NpcDialog) then return end
        local Tick = DialogTick()
        local queue, text = {}, "Page one"
        local source = { Remove = function(_, clip)
            for i, c in ipairs(queue) do
                if c == clip then return table.remove(queue, i) end
            end
        end }
        local function Say(id, npc) queue[#queue + 1] = { id = id, present = { header = npc, label = id }, source = source } end
        local function Waiting()
            local ids = {}
            for _, c in ipairs(queue) do ids[#ids + 1] = c.id end
            return table.concat(ids, ",")
        end
        local gossip = Frame()
        local stubs = {
            Spoken = { IsCompatible = function() return true end, GetCurrent = function() return queue[1] end,
                GetNowPlaying = function() return queue[1] end, IsPaused = function() return false end,
                GetQueue = function() return { unpack(queue) } end, Skip = function() table.remove(queue, 1) end },
            GossipFrame = gossip,
            QuestFrame = false,
            UnitName = function() return "Hilda" end,
            C_GossipInfo = { GetText = function() return text end, GetAvailableQuests = function() return {} end,
                GetActiveQuests = function() return {} end, GetOptions = function() return {} end },
        }
        local saved = {}
        for k, v in pairs(stubs) do saved[k] = rawget(_G, k) rawset(_G, k, v) end
        local S = IN.Settings()
        local on = S.npcDialog
        S.npcDialog = true
        local turned, closed
        local ok, err = pcall(function()
            Tick()
            Say("one", "Hilda")
            Tick()
            text = "Page two"
            Tick()
            turned = Waiting()
            queue = {}
            Say("two", "Hilda")
            Say("three", "Hilda")
            Say("zone", "Tirisfal")
            Tick()
            gossip:Hide()
            Tick()
            closed = Waiting()
        end)
        S.npcDialog = on
        for k in pairs(stubs) do rawset(_G, k, saved[k]) end
        if not ok then error(err, 0) end
        if turned ~= "" then error("the last page's line still there: " .. turned, 0) end
        if closed ~= "zone" then error("left after closing: " .. closed, 0) end
    end },
    -- (S-4: a dialog closed in combat leaves the game's mark on its giver; it is cleared
    -- once combat ends, and a dialog open at that point keeps it)
    { name = "npc dialog: giver's mark cleared after combat", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.NpcDialog) then return end
        local Tick = DialogTick()
        local giver, gossip, combat = Frame(), Frame(), false
        local marked, cleared = {}, {}
        local stubs = {
            Spoken = { IsCompatible = function() return true end, GetCurrent = function() return nil end,
                GetNowPlaying = function() return nil end, IsPaused = function() return false end,
                GetQueue = function() return {} end, Skip = function() end },
            GossipFrame = gossip,
            QuestFrame = false,
            UnitName = function() return "Hilda" end,
            C_GossipInfo = { GetText = function() return "Page" end, GetAvailableQuests = function() return {} end,
                GetActiveQuests = function() return {} end, GetOptions = function() return {} end },
            VoiceOver = { QuestsTab = { giverButton = giver } },
            InCombatLockdown = function() return combat end,
            SmartNavigation_MarkFrameIgnored = function(b) marked[#marked + 1] = b end,
            SmartNavigation_ClearIgnoreStatus = function(b) cleared[#cleared + 1] = b end,
        }
        local saved = {}
        for k, v in pairs(stubs) do saved[k] = rawget(_G, k) rawset(_G, k, v) end
        local S = IN.Settings()
        local on = S.npcDialog
        S.npcDialog = true
        local ok, err = pcall(function()
            Tick()
            assert(#marked == 1 and marked[1] == giver, "the giver is marked with the dialog open")
            combat = true
            gossip:Hide()
            Tick()
            assert(#cleared == 0, "the mark cleared in combat")
            combat = false
            fire("PLAYER_REGEN_ENABLED")
            assert(#cleared == 1 and cleared[1] == giver, "cleared once after combat, got " .. #cleared)
            gossip:Show()
            Tick()
            assert(#marked == 2, "the giver marked again")
            fire("PLAYER_REGEN_ENABLED")
            assert(#cleared == 1, "a dialog open after combat keeps the mark, got " .. #cleared)
            gossip:Hide()
            Tick()
            assert(#cleared == 2, "closed out of combat clears the kept mark, got " .. #cleared)
        end)
        S.npcDialog = on
        for k in pairs(stubs) do rawset(_G, k, saved[k]) end
        if not ok then error(err, 0) end
    end },
    { name = "Spoken's actions only with Spoken", fn = function()
        local AC = rawget(_G, "ImprovedForever") and ImprovedForever.Actions
        if not AC then return end
        local function Offered()
            local n = 0
            for _, key in ipairs(AC.Windows()) do
                if key == "voicestop" or key == "voiceskip" then n = n + 1 end
            end
            return n
        end
        local was = SlashCmdList.SPOKEN
        SlashCmdList.SPOKEN = nil
        local without = Offered()
        SlashCmdList.SPOKEN = function() end
        local with = Offered()
        SlashCmdList.SPOKEN = was
        assert(without == 0 and with == 2, "offered " .. without .. " without, " .. with .. " with")
        assert(AC.Macro("voicestop") == "/spoken stop", "stop's macro")
    end },
    -- (drawn from a character with a bag and a bank tab written; every press once)
    { name = "bags window", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BG = IF and IF.Bags
        if not BG then return end
        BG.Chars()[BG.Me()] = { name = "Me", class = "WARRIOR", level = 8, money = 12345, bagsAt = 0,
            bags = { { size = 12, slots = { [1] = "6948", [3] = "2589:20", [5] = "item:2036:15::::::::8#2" } } },
            bank = { { item = 4496, size = 6, slots = { [2] = "2589:5" } } } }
        BG.Open()
        for _, b in ipairs({ "PADDDOWN", "PADDRIGHT", "PADDUP", "PADDLEFT", "PADRSHOULDER", "PADLSHOULDER",
            "PADRSTICK", "PAD4", "PADBACK" }) do
            IF.Bags.Press(b)
        end
        -- (away by Select: its watch a frame)
        local win = rawget(_G, "ImprovedForeverBagsWindow")
        win:GetScript("OnUpdate")(win)
        IF.Bags.Press("PAD2")
        BG.Toggle()
    end },
    { name = "bags window: no tooltip on an empty slot", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BG = IF and IF.Bags
        if not BG then return end
        local pad, setLink, hide = IF.Input.Pad, rawget(GameTooltip, "SetHyperlink"), rawget(GameTooltip, "Hide")
        local shown
        GameTooltip.SetHyperlink = function(_, link) shown = link end
        GameTooltip.Hide = function() shown = nil end
        BG.Chars()[BG.Me()] = { name = "Me", bagsAt = 0, bags = { { size = 2, slots = { [1] = "6948" } } } }
        BG.Open()
        -- (only now: the stand-in has no game cursor to dim as a window opens with the pad)
        IF.Input.Pad = function() return true end
        BG.Press("PADDLEFT")
        local onItem = shown
        BG.Press("PADDRIGHT")
        local onEmpty = shown
        BG.Press("PAD2")
        IF.Input.Pad, GameTooltip.SetHyperlink, GameTooltip.Hide = pad, setLink, hide
        assert(onItem == "item:6948", "no tooltip on the item")
        assert(onEmpty == nil, "the item's tooltip still up on the empty slot")
    end },
    { name = "bags window: a slot's quality from its link", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BG = IF and IF.Bags
        if not BG then return end
        local quality, asked = C_Item.GetItemQualityByID, nil
        C_Item.GetItemQualityByID = function(item)
            asked = item
            return 2
        end
        BG.Chars()[BG.Me()] = { name = "Me", bagsAt = 0, bags = { { size = 1, slots = { "item:2036:15::::::::8" } } } }
        BG.Open()
        BG.Press("PAD2")
        C_Item.GetItemQualityByID = quality
        assert(asked == "item:2036:15::::::::8", "asked by " .. tostring(asked))
    end },
    -- (the tooltip says which slot the pad is on)
    { name = "bags window: equipment", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BG = IF and IF.Bags
        if not BG then return end
        local pad, setLink, hide = IF.Input.Pad, rawget(GameTooltip, "SetHyperlink"), rawget(GameTooltip, "Hide")
        local info, level = C_Item.GetItemInfo, C_Item.GetDetailedItemLevelInfo
        local shown
        C_Item.GetItemInfo = function() return "An item", nil, 2 end
        C_Item.GetDetailedItemLevelInfo = function() return 17 end
        GameTooltip.SetHyperlink = function(_, link) shown = link end
        GameTooltip.Hide = function() shown = nil end
        -- (the worn links are the core's, the ammo Bags' own)
        BG.Chars()[BG.Me()] = { name = "Me", bagsAt = 0, bags = {}, ammo = "2512:200" }
        local charSkills = IF.db.charSkills
        IF.db.charSkills = { ["Realm-Player"] = { seen = 0, worn = {
            [1] = "|Hitem:2036:15::::::::8|h[A]|h", [10] = "|Hitem:6948|h[A]|h", [18] = "|Hitem:2504|h[A]|h" } } }
        BG.Open()
        BG.Press("PADLSHOULDER")
        IF.Input.Pad = function() return true end
        local seen = {}
        local function Step(button, times)
            for _ = 1, times or 1 do BG.Press(button) end
            seen[#seen + 1] = tostring(shown)
        end
        Step("PADDUP")
        Step("PADDRIGHT")
        Step("PADDDOWN")
        Step("PADDDOWN", 8)
        Step("PADDLEFT")
        BG.Press("PAD2")
        IF.Input.Pad, GameTooltip.SetHyperlink, GameTooltip.Hide = pad, setLink, hide
        C_Item.GetItemInfo, C_Item.GetDetailedItemLevelInfo = info, level
        IF.db.charSkills = charSkills
        -- (head, hands, waist, ammo, ranged)
        local got = table.concat(seen, " ")
        assert(got == "item:2036:15::::::::8 item:6948 nil item:2512 item:2504", got)
    end },
    { name = "bags: equipment written down", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BG = IF and IF.Bags
        if not BG then return end
        local names = { "GetInventoryItemID", "GetInventoryItemLink", "GetInventoryItemCount", "UnitUsesAmmo" }
        local was = {}
        for _, name in ipairs(names) do was[name] = rawget(_G, name) end
        -- (no bags: the stand-in has no bag numbers)
        local bagIDs = BG.BagIDs
        BG.BagIDs = function() return {} end
        local usesAmmo = true
        local worn = { [0] = 2512, [1] = 6948, [16] = 2036 }
        GetInventoryItemID = function(_, slot) return worn[slot] end
        GetInventoryItemLink = function(_, slot)
            if not worn[slot] then return nil end
            return slot == 16 and "|Hitem:2036:15::::::::8|h[A]|h" or "|Hitem:" .. worn[slot] .. "::::::::8|h[A]|h"
        end
        GetInventoryItemCount = function() return 200 end
        UnitUsesAmmo = function() return usesAmmo end
        -- (the event that writes at once)
        fire("BANKFRAME_CLOSED")
        local charSkills = IF.db.charSkills
        IF.db.charSkills = {}
        local me = BG.Chars()[BG.Me()]
        me.gear = { [1] = "1" }
        fire("PLAYER_ENTERING_WORLD")
        local oldGone = me.gear == nil
        fire("BANKFRAME_CLOSED")
        local archer = BG.Chars()[BG.Me()].ammo
        usesAmmo = false
        fire("BANKFRAME_CLOSED")
        local other = BG.Chars()[BG.Me()]
        -- (the core's: worn slots 1 and 16 with the enchant, after the equipment changed)
        fire("PLAYER_EQUIPMENT_CHANGED")
        local core = IF.db.charSkills["Realm-Player"].worn
        -- (an enchant put on later: only the worn links read again)
        worn[1] = 6949
        fire("UNIT_INVENTORY_CHANGED", "player")
        local enchanted = IF.db.charSkills["Realm-Player"].worn[1]
        IF.db.charSkills = charSkills
        for _, name in ipairs(names) do rawset(_G, name, was[name]) end
        BG.BagIDs = bagIDs
        assert(oldGone, "an old gear table kept")
        assert(other.gear == nil and BG.Chars()[BG.Me()].gear == nil, "Bags keeps no equipment")
        assert(core[1] == "|Hitem:6948::::::::8|h[A]|h" and core[16] == "|Hitem:2036:15::::::::8|h[A]|h" and core[2] == nil, "worn items")
        assert(enchanted == "|Hitem:6949::::::::8|h[A]|h", "worn link read again: " .. tostring(enchanted))
        assert(archer == "2512:200", "ammo: " .. tostring(archer))
        assert(other.ammo == nil, "ammo of a character that uses none")
        -- (the key of Bags -> the core's: first name, the realm after the first hyphen)
        local keys = IF.db.charSkills
        IF.db.charSkills = { ["-Toller Troll"] = { worn = { [1] = "|Hitem:5|h[A]|h" } }, ["Azjol-Nerub-Toller Troll"] = { worn = { [1] = "|Hitem:6|h[A]|h" } } }
        local a, b = BG.Gear("Toller Troll-"), BG.Gear("Toller Troll-Azjol-Nerub")
        local none, first = BG.Gear("Nobody-"), BG.Gear("Toller-")
        IF.db.charSkills = keys
        assert(a and a[1] == "5" and b and b[1] == "6" and none == nil and first == nil, "key mapping")
    end },
    -- (a face button in a text the player reads: {A} / {B} / {X} / {Y}, named for the pad in use, IF.PadText)
    { name = "button names for the pad", fn = function()
        local found = {}
        local p = io.popen("cd " .. ROOT .. " && grep -rlE 'Cross|Circle|Square|Triangle' --include='*.lua' ImprovedForever*"
            .. " | grep -vE 'NpcData|WikiItems|/Pad\\.lua$'")
        for file in p:lines() do
            local n = 0
            for line in io.lines(ROOT .. file) do
                n = n + 1
                -- (the line's code only, its comment cut; textures and the minimap's shape aside)
                local code = line:gsub("%-%-.*$", "")
                local lower = code:lower()
                if not lower:find("atlas") and not lower:find("texture") and not code:find("ButtonHilight")
                    and not code:find("Square minimap") then
                    for text in code:gmatch('"[^"]*"') do
                        for _, word in ipairs({ "Cross", "Circle", "Square", "Triangle" }) do
                            if text:find("%f[%a]" .. word .. "%f[%A]") then found[#found + 1] = file .. ":" .. n .. ": " .. text end
                        end
                    end
                end
            end
        end
        p:close()
        assert(#found == 0, "a face button named in a text, not {A}..{Y}:\n" .. table.concat(found, "\n"))
    end },
    -- (another language numbers, turns round or brackets the values of a game text)
    { name = "game texts: IF.ChatPattern reads any language", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        for _, row in ipairs({
            { "%d Slot %s", "16 Slot Bag", "16", "Bag" },
            { "%1$d Platz %2$s", "16 Platz Behälter", "16", "Behälter" },
            { "%2$s de %1$d casillas", "Bolsa de 16 casillas", "Bolsa", "16" },
            { "Requires Level %d", "Requires Level 20", "20" },
            { "Benötigt Stufe %d", "Benötigt Stufe 20", "20" },
            { "%d |4minute:minutes; remaining", "5 minutes remaining", "5" },
            { "%s (Complete)", "Wolves (Complete)", "Wolves" },
            { "%s (Abgeschlossen)", "Wölfe (Abgeschlossen)", "Wölfe" },
        }) do
            local a, b = row[2]:match(IF.ChatPattern(row[1]))
            assert(a == row[3] and b == row[4], row[1] .. ": " .. tostring(a) .. ", " .. tostring(b))
        end
    end },
    { name = "game texts: patterns only from IF.ChatPattern", fn = function()
        local found = {}
        local p = io.popen("cd " .. ROOT .. " && grep -rnE '[A-Z][A-Z0-9]*_[A-Z0-9_]+:gsub\\(' --include='*.lua' ImprovedForever*")
        for line in p:lines() do
            if line:gsub("%-%-.*$", ""):find("[A-Z][A-Z0-9]*_[A-Z0-9_]+:gsub%(") then found[#found + 1] = line end
        end
        p:close()
        assert(#found == 0, "a game text made a pattern by hand, not by IF.ChatPattern:\n" .. table.concat(found, "\n"))
    end },
    { name = "game texts: a finished German objective", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local QP = IF and IF.Interface and IF.Interface.QuestProgress
        if not QP then return end
        local label, _, _, done = Up(QP.Apply, "Parse", 2)("Wölfe (Abgeschlossen)")
        assert(label == "Wölfe" and done, "its name and that it is done: " .. tostring(label))
    end },
    { name = "game texts: the level cut from a German tooltip", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local TT = IF and IF.Interface and IF.Interface.Tooltip
        if not TT then return end
        local was = { rawget(_G, "TOOLTIP_UNIT_LEVEL"), rawget(_G, "LEVEL") }
        local ok, e = pcall(function()
            for _, row in ipairs({
                { "Level %s", "Level", "Level 5 Beast", "Beast" },
                { "Level %s", "Level", "Level ?? Beast", "Beast" },
                { "Stufe %s", "St.", "Stufe 5 Wildtier", "Wildtier" },
                { "Stufe %s", "St.", "Stufe 5", nil },
            }) do
                _G.TOOLTIP_UNIT_LEVEL, _G.LEVEL = row[1], row[2]
                local out = TT.WithoutLevel({ { lt = "Name" }, { lt = row[3] } })
                assert(out[1].lt == "Name" and (out[2] and out[2].lt) == row[4], row[3] .. ": " .. tostring(out[2] and out[2].lt))
            end
        end)
        rawset(_G, "TOOLTIP_UNIT_LEVEL", was[1])
        rawset(_G, "LEVEL", was[2])
        if not ok then error(e, 0) end
    end },
    { name = "game texts: a received stack in German", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Diary) then return end
        local pushed = Up(Up(IF.Diary.Handle, "HANDLERS", 0).CHAT_MSG_LOOT, "LOOT_PUSHED", 0)
        assert(IF.ChatMatch("Ihr erhaltet Gegenstände: [Item]x5", pushed), "not read as received")
    end },
    { name = "game texts: a buff's time left out in German", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local AN = IF and IF.Interface and IF.Interface.AuraNotice
        if not AN then return end
        local tips = rawget(_G, "C_TooltipInfo")
        local ok, e = pcall(function()
            for _, left in ipairs({ "Noch 5 Minuten", "Noch 1 |4Minute:Minuten;", "|cffffd100Noch 5 Minuten|r" }) do
                _G.C_TooltipInfo = { GetUnitBuffByAuraInstanceID = function()
                    return { lines = { { leftText = "Buff" }, { leftText = "Noch 5 Treffer mehr Schaden." }, { leftText = left } } }
                end }
                local out = AN.Describe({ helpful = true, auraInstanceID = 1 })
                assert(#out == 1 and out[1].lt == "Noch 5 Treffer mehr Schaden.", left .. ": " .. #out .. " lines")
            end
        end)
        rawset(_G, "C_TooltipInfo", tips)
        if not ok then error(e, 0) end
    end },
    { name = "game texts: a drink told from food in German", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local GB = IF and IF.Interface and IF.Interface.GamepadBar
        if not GB then return end
        local was = C_Spell.GetSpellName
        local ok, e = pcall(function()
            C_Spell.GetSpellName = function(id) return ({ [430] = "Trinken", [1249906] = "Nahrhaftes Getränk" })[id] end
            assert(GB.IsDrink("Trinken") and GB.IsDrink("Nahrhaftes Getränk"), "a drink taken for food")
            assert(not GB.IsDrink("Essen"), "food taken for a drink")
        end)
        C_Spell.GetSpellName = was
        if not ok then error(e, 0) end
    end },
    -- (a CVar changed: the pad's bindings set again only for the ones they read)
    { name = "bindings on CVAR_UPDATE", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local O, MW, T = IF and IF.Override, IF and IF.MyWheels, IF and IF.Touch
        local saved = { O and O.Apply, MW and MW.ApplyWheelKeys, T and T.Apply }
        local applied = 0
        if O then O.Apply = function() applied = applied + 1 end end
        if MW then MW.ApplyWheelKeys = function() applied = applied + 1 end end
        if T then T.Apply = function() applied = applied + 1 end end
        fire("CVAR_UPDATE", "Sound_MasterVolume", "0.5")
        local other = applied
        fire("CVAR_UPDATE", "GamePadEmulateShift", "PADLSHOULDER")
        if O then O.Apply = saved[1] end
        if MW then MW.ApplyWheelKeys = saved[2] end
        if T then T.Apply = saved[3] end
        assert(other == 0, "an unrelated CVar set the bindings again")
        assert(applied == (O and 1 or 0) + (MW and 1 or 0) + (T and 1 or 0), "a modifier CVar left the bindings as they were")
    end },
    -- (a press the Bindings tab refuses names its cause: one press for each)
    { name = "refused presses name their cause", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local B, N = IF and IF.Binds, IF and IF.Native
        if not (B and N) then return end
        local savedSlot, savedMod, savedStyle, savedGet = N.SlotOf, N.IsModifier, IF.PadStyle, C_CVar.GetCVar
        N.SlotOf = function(spec) return spec == "PAD1" and 1 or nil end
        N.IsModifier = function(key) return key == "PADLTRIGGER" end
        IF.PadStyle = function() return "Shapes" end
        C_CVar.GetCVar = function(name) return name == "GamePadEmulateShift" and "PADLSHOULDER" or "0" end
        local cases = {
            { "PAD1", "crossbar slot" },
            { "PAD1:double", "crossbar slot" },
            { "PADLTRIGGER", "pages the crossbar" },
            { "PADRSTICK", "wheels" },
            { "PADBACK", "touchpad" },
            { "PADLSHOULDER", "modifier" },
            { "PAD1+PAD2", "no modifier" },
            { "PAD3", "take an action" },
        }
        for _, case in ipairs(cases) do
            local why = B.NoKeyWhy(case[1])
            assert(type(why) == "string" and why ~= "", case[1] .. " names no reason")
            assert(why:find(case[2], 1, true), case[1] .. " says \"" .. why .. "\", not " .. case[2])
        end
        local held = B.NoKeyWhy("PAD1+PAD2")
        assert(held:find(B.Text("PAD1+PAD2"), 1, true), "a held button's refusal does not name the press: " .. held)
        -- (a def's own refuse names only what it takes; the shared reason gives the rest)
        local focus = B.Get("focuspanels")
        if focus then
            assert(B.Refusal(focus, "PADRSTICK"):find("wheels", 1, true), "Focus panels on R3 names no wheels")
            assert(B.Refusal(focus, "PAD1:double"):find("twice", 1, true), "Focus panels twice names no double press")
        end
        local wheel
        for _, def in ipairs(B.All()) do
            if def.id:find("^wheel:") then wheel = def break end
        end
        if wheel then
            assert(B.Refusal(wheel, "PADLTRIGGER"):find("pages the crossbar", 1, true), "a wheel on L2 names no paging")
            assert(B.Refusal(wheel, "PAD1+PADRSTICK"):find("R3 with one of", 1, true), "a wheel on R3 with a button held names no R3")
        end
        N.SlotOf, N.IsModifier, IF.PadStyle, C_CVar.GetCVar = savedSlot, savedMod, savedStyle, savedGet
    end },
    { name = "config panel presses", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Menu and #IF.Menu.TABS > 0) then return end
        local M = IF.Menu
        M.Open()
        for _, tab in ipairs(M.TABS) do
            M.SetTab(tab.key)
            for _, name in ipairs({ "DOWN", "DOWN", "RIGHT", "LEFT", "UP", "RT", "DOWN", "RIGHT", "LT",
                "Y", "UP", "LEFT", "A", "DOWN", "UP", "A", "B", "A", "B", "RT", "A", "DOWN", "A", "B" }) do
                if not M.IsOpen() then M.Open(tab.key) end
                M.Press(name)
            end
            local page = tab.page
            if page.StickStep then page:StickStep(1) M.Render() end
            if page.StickSide then page:StickSide(1) M.Render() end
        end
        M.Close()
    end },
    -- (Immersion's quest page: every reward the game's window lists, in its
    -- order (choices, spells, items, currencies), one not loaded yet kept in
    -- its place, each one ours for the game's button the pad is on)
    { name = "immersion quest rewards", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.NpcDialog) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local Tick = DialogTick()
        check(Tick, "the dialog's Tick is found")
        local Detail, Build, KeyOf = Up(Tick, "Detail", 2), Up(Tick, "Build", 0), Up(Tick, "KeyOf", 0)
        local saved = {}
        local stubs = {
            GetNumQuestChoices = function() return 1 end,
            GetNumQuestRewards = function() return 2 end,
            GetQuestItemInfo = function(kind, i)
                if kind == "reward" and i == 2 then return nil end
                return kind .. i, 100 + i, 1
            end,
            GetQuestItemInfoLootType = function() return 0 end,
            GetQuestID = function() return 5 end,
            GetRewardTitle = function() return "the Brave" end,
            C_QuestInfoSystem = {
                GetQuestRewardSpells = function() return { 123 } end,
                GetQuestRewardSpellInfo = function() return { texture = 7, name = "Mining", isTradeskillSpell = true } end,
                GetQuestRewardCurrencies = function() return { { texture = 8, name = "Mark", totalRewardAmount = 3, currencyID = 1 } } end,
            },
            C_SpellBook = { IsSpellInSpellBook = function() return false end },
            C_QuestOffer = { GetQuestOfferMajorFactionReputationRewards = function() return nil end },
            CurrencyContainerUtil = { GetCurrencyContainerInfo = function(_, amount, name, texture) return name, texture, amount end },
        }
        for k, v in pairs(stubs) do saved[k] = rawget(_G, k) rawset(_G, k, v) end
        local ok, err = pcall(function()
            local d = Detail()
            local keys = {}
            for _, it in ipairs(d.items) do keys[#keys + 1] = it.key end
            check(table.concat(keys, ",") == "choice:1,spell:123,reward:1,reward:2,reward:c1",
                "the rewards in the game's order: " .. table.concat(keys, ","))
            check(d.pending and d.lines[1] == "Title: the Brave", "a reward waits for its data; the title a line")
            Build(d)
            local byKey = Up(Build, "byKey", 0)
            local spell = byKey[KeyOf({ rewardSpellID = 123 })]
            local currency = byKey[KeyOf({ type = "reward", objectType = "currency", GetID = function() return 1 end })]
            local item = byKey[KeyOf({ type = "reward", objectType = "item", GetID = function() return 2 end })]
            check(spell and spell.spellID == 123, "the game's spell button is our spell")
            check(currency and currency.currency and currency.index == 1, "the game's currency button is our currency")
            -- (rawget: the stand-in's frames answer any unset field)
            check(item and not rawget(item, "currency") and item.index == 2, "the game's item button is our item, not the currency")
        end)
        for k in pairs(stubs) do rawset(_G, k, saved[k]) end
        check(ok, err)
        -- (Spoken_Quests' Contribute button faded with the game's window, also without its Listen button)
        local FadeSubtitle = Up(Tick, "FadeSubtitle", 0)
        local F, contribute, faded = ImprovedForever.Focus, Frame(), false
        local fade = F.Fade
        F.Fade = function(region, on) if region == contribute then faded = on end end
        rawset(_G, "VoiceOver", { ContributeButton = { button = contribute } })
        FadeSubtitle(true)
        F.Fade = fade
        rawset(_G, "VoiceOver", nil)
        check(faded, "Contribute not faded without the Listen button")
    end },
    -- (two of ours: the one opened last holds the pad, both name the other in
    -- their legend, and L2 / R2 moves the pad either way)
    { name = "focus switch between two of ours", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Focus and IF.Focus.Switch) then return end
        local F = IF.Focus
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local function Window(x)
            local w = CreateFrame("Frame")
            w.__shown = true
            function w:GetCenter() return x, 300 end
            function w:GetEffectiveScale() return 1 end
            return w
        end
        local scale = rawget(UIParent, "GetEffectiveScale")
        rawset(UIParent, "GetEffectiveScale", function() return 1 end)
        local left, right = Window(100), Window(500)
        local a, b = F.Switch(left), F.Switch(right)
        a:Take()
        b:Take()
        check(F.Holding() == right and a.focus == "game", "the last opened holds the pad")
        local hint = b:Hint()
        check(hint and hint[2] == "LT", "its legend names L2 to the other")
        check(b:Press("LT") and F.Holding() == left, "L2 hands the pad over")
        hint = a:Hint()
        check(hint and hint[2] == "RT", "the other's legend names R2 back")
        check(a:Press("RT") and F.Holding() == right, "R2 hands it back")
        left.__shown, right.__shown = false, false
        rawset(UIParent, "GetEffectiveScale", scale)
    end },
    { name = "zone map of the core, no Wiki", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if BARE then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        check(IF and IF.ZoneMap, "the core has no zone map")
        local Z = IF.ZoneMap
        local saved = {}
        local function Set(t, k, v)
            saved[#saved + 1] = { t, k, rawget(t, k) }
            rawset(t, k, v)
        end
        -- (the stand-in QuestieDB's zone: area 12 is map 1429)
        check(Z.UiMap(12) == 1429, "the zone's map")
        check(Z.UiMap(nil) == nil and Z.UiMap(999999) == nil, "a zone with no map")
        local layer = { layerWidth = 1024, layerHeight = 512, tileWidth = 256, tileHeight = 256 }
        local files = {}
        for i = 1, 8 do files[i] = 1000 + i end
        Set(C_Map, "GetMapArtLayers", function(map) return map == 1429 and { layer } or nil end)
        Set(C_Map, "GetMapArtLayerTextures", function() return files end)
        Set(_G, "C_MapExplorationInfo", { GetExploredMapTextures = function() return {} end })
        Set(_G, "UiMapPoint", { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end })
        Set(C_Map, "CanSetUserWaypointOnMap", function(map) return map == 1429 end)
        local point
        Set(C_Map, "SetUserWaypoint", function(p) point = p end)
        local ok, e = pcall(function()
            local wide, narrow = Z.New(CreateFrame("Frame"), 760), Z.New(CreateFrame("Frame"), 400)
            check(wide:Draw(1429) and narrow:Draw(1429), "the art not drawn")
            check(#wide.tiles == 8 and #narrow.tiles == 8, "the base tiles not drawn")
            local w1, h1 = wide.art:GetSize()
            local w2, h2 = narrow.art:GetSize()
            check(w1 == 760 and h1 == 380, "the wide map's size not from its art")
            check(w2 == 400 and h2 == 200, "the narrow map's size not from its art")
            check(not Z.New(CreateFrame("Frame"), 300):Draw(999), "a map with no art drawn")
            check(Z.Waypoint({ area = 12, x = 50, y = 20 }), "the waypoint not set")
            check(point and point.map == 1429 and point.x == 0.5 and point.y == 0.2, "the waypoint not on the zone's map")
            check(not Z.Waypoint(nil) and not Z.Waypoint({ area = 999999, x = 1, y = 1 }), "a waypoint set with no map")
        end)
        for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
        if not ok then error(e, 0) end
    end },
    { name = "zone map left the Wiki, no forwarding left", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local LB = IF and IF.Wiki
        if not LB then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        check(LB.UiMap == nil, "the Wiki still forwards UiMap")
        check(LB.Waypoint == nil, "the Wiki still has its own waypoint")
        check(LB.PlayerArea == nil, "the Wiki still exports PlayerArea")
        check(IF.ZoneMap and IF.ZoneMap.UiMap and IF.ZoneMap.Waypoint, "the zone map is not the core's")
    end },
    -- (the core's dropdown: an action closes it and runs; a hold entry runs
    -- only when Cross is let go after its hold, whatever else is let go)
    { name = "dropdown actions", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Dropdown) then return end
        local now, ran, getTime = 1000, {}, GetTime
        GetTime = function() return now end
        local menu = IF.Dropdown(CreateFrame("Frame"))
        local function build()
            return {
                { kind = "action", text = "go", run = function() ran[#ran + 1] = "go" end },
                { kind = "action", text = "hold", hold = 1, run = function() ran[#ran + 1] = "hold" end },
            }
        end
        menu:Open(build)
        menu:Press("A", true)
        assert(ran[1] == "go" and not menu:IsShown(), "an action runs and closes the menu")
        menu:Open(build)
        menu:Press("DOWN", true)
        menu:Press("A", true)
        now = now + 0.5
        menu:Press("A", false)
        assert(#ran == 1 and menu:IsShown(), "a hold let go early runs nothing")
        menu:Press("A", true)
        now = now + 2
        menu:Press("DOWN", false)
        menu:Press("A", false)
        assert(ran[2] == "hold" and not menu:IsShown(), "a full hold runs and closes the menu")
        GetTime = getTime
    end },
    -- (the navigator's Y on an item: the menu shown on the press, with the
    -- item's entries; the game errors on a nil bag or slot)
    { name = "navigator item menu", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Navigator and IF.Dropdown) then return end
        local getInfo = C_Container.GetContainerItemInfo
        -- (level 0: a message without a place, which the report would drop)
        local function check(ok, msg) if not ok then error(msg, 0) end end
        C_Container.GetContainerItemInfo = function(bag, slot)
            check(type(bag) == "number" and type(slot) == "number", "the item's bag and slot reach the game")
            return { itemID = 25, stackCount = 5, hyperlink = "[Sword]", quality = 1 }
        end
        local nav = IF.Navigator.New(CreateFrame("Frame"))
        local item = CreateFrame("Button")
        item.GetBagID = function() return 0 end
        item.GetID = function() return 3 end
        nav.on, nav.sel = true, item
        local ok, err = pcall(nav.Press, nav, "PAD4", true)
        C_Container.GetContainerItemInfo = getInfo
        check(ok, err)
        check(nav:MenuShown(), "Y opens the menu on the press")
        local kinds = {}
        for _, e in ipairs(nav.menu.entries) do kinds[#kinds + 1] = e.kind end
        check(nav.menu.entries[1].text == "[Sword]" and #kinds >= 3,
            "the menu has the item's title and entries: " .. table.concat(kinds, ","))
        nav.menu:Close()
    end },
    -- (UISpecialFrames at login: another addon's window joins L2 / R2; the game's,
    -- ours don't)
    { name = "addon windows from UISpecialFrames", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local W = IF and IF.AddonWindows
        if not W then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        check(W.Watched(OtherAddonWindow), "another addon's window joins")
        check(not W.Watched(GameSpecialWindow), "the game's doesn't")
        check(not W.Watched(GameFrameListedByAddon), "a game frame another addon listed doesn't")
        check(not W.Watched(ImprovedForeverSpecialWindow), "ours doesn't")
        IF.db.addonWindows = false
        local off = not W.Scanned()
        IF.db.addonWindows = nil
        check(off and W.Scanned(), "the General tab's switch turns them off and on")
        -- (out of the way of the checks after: closing a window hands the pad to the nearest shown)
        for _, name in ipairs(UISpecialFrames) do _G[name].__shown = false end
    end },
    -- (a held D-pad repeat steps through its press's list, the window's tree walked once)
    { name = "navigator held repeat", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Navigator) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local root, buttons, walks = CreateFrame("Frame"), {}, 0
        for i = 1, 3 do
            local b = CreateFrame("Button")
            b.GetCenter = function() return i * 50, 100 end
            b.GetWidth = function() return 40 end
            b.GetObjectType = function() return "Button" end
            b.IsEnabled = function() return true end
            b.IsMouseEnabled = function() return true end
            b.navigatorSkip, b.smartNavigationIgnored = false, false
            buttons[i] = b
        end
        root.GetChildren = function() walks = walks + 1 return unpack(buttons) end
        local nav = IF.Navigator.New(CreateFrame("Frame"), root)
        nav.on, nav.sel = true, buttons[1]
        nav:Press("PADDRIGHT", true)
        check(nav.sel == buttons[2] and walks == 1, "the press walks the tree and steps")
        nav:Move("PADDRIGHT", true)
        check(nav.sel == buttons[3] and walks == 1, "the repeat steps without a walk")
        nav:Press("PADDRIGHT", false)
        nav:Press("PADDLEFT", true)
        check(nav.sel == buttons[2] and walks == 2, "a new press walks again")
        nav:Press("PADDLEFT", false)
    end },
    -- (a bag slot read: bag and slot of a bag button, nil for anything else, never an error)
    { name = "bag slot read", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.BagSlot) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local function none(...) return select("#", ...) == 0 or (select(1, ...) == nil and select(2, ...) == nil) end
        local b, s = IF.BagSlot({ GetBagID = function() return 2 end, GetID = function() return 3 end })
        check(b == 2 and s == 3, "a bag button gives bag and slot")
        check(none(IF.BagSlot({ GetID = function() return 3 end })), "no GetBagID gives nil")
        check(none(IF.BagSlot({ GetBagID = function() error("boom") end, GetID = function() return 3 end })),
            "an erroring GetBagID gives nil")
        check(none(IF.BagSlot({ GetBagID = function() return nil end, GetID = function() return 3 end })),
            "a nil bag gives nil, and no slot")
        check(none(IF.BagSlot(nil)), "nil gives nil")
    end },
    -- (a legend keeps its prompts by content: a new, equal defs table builds no frames; other text does)
    { name = "legend keeps prompts by content", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.InputLegend and IF.Input) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local function defs(text)
            return { { "PAD1", "A", text }, { "PADB", { "PADLSHOULDER", "PADRSHOULDER" }, "Pair" },
                { glyph = "DPAD_LR", text = "Glyph" }, { "PAD3", "X", "Hold", hold = true } }
        end
        local padWas = IF.Input.Pad
        local ok, e = pcall(function()
            local legend = IF.InputLegend(CreateFrame("Frame"))
            for _, pad in ipairs({ true, false }) do
                IF.Input.Pad = function() return pad end
                legend:SetPress(function() end)
                local first = #frames + 1
                legend:Set(defs("Same" .. tostring(pad)))
                local n = #frames
                for _ = 1, 10 do legend:Set(defs("Same" .. tostring(pad))) end
                check(#frames == n, "an equal defs table built frames (pad " .. tostring(pad) .. ")")
                local function shownIn(a, b)
                    local c = 0
                    for i = a, b do if frames[i]:IsShown() then c = c + 1 end end
                    return c
                end
                local before = shownIn(first, n)
                legend:Set(defs("Other" .. tostring(pad)))
                check(#frames > n, "other text built no prompts (pad " .. tostring(pad) .. ")")
                -- (the stub's SetParent does nothing, so the prompts' own children are counted too)
                check(before > 0, "the first content shows no prompt (pad " .. tostring(pad) .. ")")
                check(shownIn(n + 1, #frames) > 0, "the new content shows no prompt (pad " .. tostring(pad) .. ")")
                check(shownIn(first, n) < before, "the earlier content stays shown (pad " .. tostring(pad) .. ")")
            end
        end)
        IF.Input.Pad = padWas
        if not ok then error(e, 0) end
    end },
    -- (a prompt of ours joins the game's legend box: the box is only read, the prompt is laid out
    -- only when the box is another one or the prompt was hidden, and hidden with no box)
    { name = "legend prompt joins a box", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local function check(ok, msg) if not ok then error(msg, 0) end end
        check(IF and IF.LegendPrompt and IF.Input, "no IF.LegendPrompt: the prompts can't join the game's legend")
        local box = CreateFrame("Frame")
        box.GetFrameStrata = function() return "HIGH" end
        box.GetFrameLevel = function() return 5 end
        local touched = false
        for _, name in ipairs({ "SetWidth", "SetHeight", "SetSize", "SetPoint", "ClearAllPoints",
            "SetFrameStrata", "SetFrameLevel", "SetAlpha", "Show", "Hide", "SetShown" }) do
            box[name] = function() touched = true end
        end
        local padWas = IF.Input.Pad
        local ok, e = pcall(function()
            IF.Input.Pad = function() return true end
            local prompt = IF.LegendPrompt({ { "PAD4", nil, "Tasks" } })
            local sets, strata, level = 0, nil, 0
            local set = prompt.Set
            prompt.Set = function(self, defs) sets = sets + 1 return set(self, defs) end
            prompt.SetFrameStrata = function(_, s) strata = s end
            prompt.SetFrameLevel = function(_, l) level = l end
            prompt:Join(box)
            check(prompt:IsShown(), "no prompt beside a box")
            check(strata == "HIGH" and level > 5, "not the box's strata, or not above its level")
            local _, relative, relativePoint, x = prompt:GetPoint(1)
            check(relative == box and relativePoint == "TOPRIGHT" and x == -6, "not joined to the box's right edge, top")
            local _, below, belowPoint, belowX = prompt:GetPoint(2)
            check(below == box and belowPoint == "BOTTOMRIGHT" and belowX == -6, "not joined to the box's right edge, bottom")
            -- (the game lays its box out again: the prompt stays where it is, it is not laid out again)
            for _ = 1, 5 do prompt:Join(box) end
            check(sets == 1, "laid out again for the same box")
            local _, now, nowPoint, nowX = prompt:GetPoint(1)
            check(prompt:IsShown() and now == box and nowPoint == "TOPRIGHT" and nowX == -6,
                "the prompt moved or hid on the box's reset")
            prompt:Hide()
            prompt:Join(box)
            check(sets == 2 and prompt:IsShown(), "a hidden prompt not shown again")
            prompt:Join(nil)
            check(not prompt:IsShown(), "no box, prompt shown")
            -- (rawget: a stand-in frame answers an unset field with a stub, not nil)
            check(rawget(prompt, "defs") == nil, "a prompt with no box keeps its defs: the input's relayout shows it")
            -- (two at the same box: side by side; the first gone, the second at the box)
            local second = IF.LegendPrompt({ { "PAD4", nil, "Wiki" } })
            prompt:Join(box)
            second:Join(box)
            check(select(2, second:GetPoint(1)) == prompt, "a second prompt over the first")
            prompt:Join(nil)
            second:Join(box)
            check(select(2, second:GetPoint(1)) == box, "the second prompt stays beside a hidden one")
            second:Join(nil)
            check(not touched, "the game's box was set")
        end)
        IF.Input.Pad = padWas
        if not ok then error(e, 0) end
    end },
    -- (the old prompts' width juggling and fallback box are gone from the modules: the game's legend
    -- box is only read, the prompts join it through IF.LegendPrompt)
    { name = "no width juggling of the game's legend", fn = function()
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local gone = { "setWidth", "baseWidth", "GiveBackWidth", "PlacePrompt", "PlaceInLegend", "PlaceLootPrompt",
            "HidePrompt", "HideLootPrompt", "InPrompt", "addLegend", "addPrompts", "local function Prompt(", "local function LootPrompt(" }
        local found = {}
        for _, file in ipairs({ "ImprovedForever/Pad.lua", "ImprovedForever_Auction/TaskCraft.lua",
            "ImprovedForever_Auction/VendorTasks.lua", "ImprovedForever_Junk/Destroy.lua" }) do
            local n = 0
            for line in io.lines(ROOT .. file) do
                n = n + 1
                for _, name in ipairs(gone) do
                    if line:find(name, 1, true) then found[#found + 1] = file .. ":" .. n .. ": " .. name end
                end
            end
        end
        check(#found == 0, "the old prompt code is back:\n" .. table.concat(found, "\n"))
    end },
    -- (each prompt of ours gives its defs as the module shows them: the profession's a pair with
    -- its text, the vendor's and the loot window's one key; a prompt with no box has none to relay)
    { name = "legend prompt defs", fn = function()
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local want = {
            { "ImprovedForever_Auction/TaskCraft.lua", 'IF.LegendPrompt({ { { ADD_HELD, ADD_KEY }, nil, "Add Task", plus = true } })' },
            { "ImprovedForever_Auction/VendorTasks.lua", 'IF.LegendPrompt({ { KEY, nil, "Tasks" } })' },
            { "ImprovedForever_Junk/Destroy.lua", 'IF.LegendPrompt({ { LOOT_KEY, nil, "Destroy" } })' },
        }
        for _, w in ipairs(want) do
            local found = false
            for line in io.lines(ROOT .. w[1]) do
                if line:find(w[2], 1, true) then found = true end
            end
            check(found, w[1] .. " doesn't give its prompt: " .. w[2])
        end
    end },
    -- (a switch's legend entry: the same table while it stays the same, a new one when it changes)
    { name = "switch hint kept", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Focus and IF.Focus.Switch) then return end
        local label = "Character"
        local sw = IF.Focus.Switch(CreateFrame("Frame"), { label = function() return label end })
        -- (never holding the pad, which the other checks look at)
        sw.focus = "game"
        sw.Behind = function() return label, "LT" end
        local first = sw:Hint()
        if sw:Hint() ~= first then error("a new table for the same entry", 0) end
        label = "Bank"
        local second = sw:Hint()
        if second == first or second[3] ~= "Bank" then error("the old table for a changed entry", 0) end
    end },
    -- (the navigator's legend names the window switch's L2 / R2 just before B, while nav.hint gives one)
    { name = "navigator legend switch", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Navigator and IF.InputLegend) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local nav = IF.Navigator.New(CreateFrame("Frame"))
        nav.on = true
        local hint = { "PADRTRIGGER", "RT", "Character", pad = true }
        nav.hint = function() return hint end
        nav:ShowLegend()
        local defs = nav.legend.defs
        check(defs and defs[#defs - 1] == hint and defs[#defs][1] == "PAD2", "the switch's entry just before B")
        hint = nil
        nav:ShowLegend()
        defs = nav.legend.defs
        check(defs and defs[#defs - 1][1] ~= "PADRTRIGGER", "no switch: no entry")
    end },
    -- (a window the frame manager shows and focuses while the panel is up:
    -- the panel stays open behind it; in front again when it closes, or on
    -- opening or toggling the panel)
    { name = "panel behind a game window", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Menu and #IF.Menu.TABS > 0) then return end
        local M = IF.Menu
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local shown
        for _, h in ipairs(tableHooks) do
            if h.name == "FrameShown" then shown = h.fn end
        end
        check(shown, "the panel hooks the frame manager's FrameShown")
        local gamepadMode = GamepadMode
        local game = CreateFrame("Frame")
        local manager = { shownFrames = { game }, focusedFrame = game, isUIFocused = true }
        GamepadMode = { FrameControlsManager = manager }
        M.Open()
        shown(manager, game)
        check(M.IsOpen() and M.Behind(), "a window shown takes the pad, the panel stays open behind it")
        M.Open()
        check(not M.Behind(), "opening the panel again brings it to front")
        shown(manager, game)
        M.Toggle()
        check(M.IsOpen() and not M.Behind(), "the toggle brings it to front, not closed")
        shown(manager, game)
        game:Hide()
        M.OnUpdate(0)
        check(M.IsOpen() and not M.Behind(), "the window closing brings the panel to front")
        GamepadMode = gamepadMode
        M.Close()
    end },
    -- (the Addons tab: /if addons opens on it; L1 / R1 jump between addons;
    -- A runs a command (by the secure button on the pad) or opens a page)
    { name = "addons tab", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Addons and IF.Menu) then return end
        local M, AD = IF.Menu, IF.Addons
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local commands, ran = AD.Commands, nil
        SlashCmdList.ALPHA = function(msg) ran = msg end
        AD.Commands = function()
            return {
                { title = "Alpha", entries = { { kind = "slash", text = "/al", key = "ALPHA", aliases = { "/al" } },
                    { kind = "settings", text = "Alpha", id = 7, openable = true } } },
                { title = "Beta", entries = { { kind = "ldb", text = "Beta" } } },
            }
        end
        IF.RunCommand("addons")
        check(M.IsOpen() and M.tab == "addons", "/if addons opens the panel on the Addons tab")
        local page
        for _, tab in ipairs(M.TABS) do
            if tab.key == "addons" then page = tab.page end
        end
        local function verb()
            for _, h in ipairs(page:Help()) do
                if h.press == "A" then return h.verb end
            end
        end
        check(verb() == "Run" and page:PadButton("PAD1") == "ImprovedForeverAddonsRun"
            and ImprovedForeverAddonsRun:GetAttribute("macrotext") == "/al", "A on a command runs it by the secure button")
        M.Press("A")
        check(ran == "", "A clicked runs the command without arguments")
        M.Press("DOWN")
        check(verb() == "Open" and page:PadButton("PAD1") == nil, "A on a settings page opens it")
        M.Press("RB")
        check(page:Entry().text == "Beta", "R1 jumps to the next addon")
        M.Press("RB")
        check(page:Entry().text == "Beta", "R1 on the last addon stays")
        M.Press("LB")
        check(page:Entry().text == "/al", "L1 jumps to the previous addon's first entry")
        AD.Commands, SlashCmdList.ALPHA = commands, nil
        M.Close()
    end },
    -- (the Immersion module: the party cards on a target change, previewed and back)
    { name = "party cards", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local PC = IF and IF.Interface and IF.Interface.PartyCards
        if not PC then return end
        -- (your target's card marked in gold, unmarked once you target another)
        local card, isUnit = _G.ImprovedForeverPartyCard1, UnitIsUnit
        -- (no preview: the stand-in's frames answer an unset field)
        card.sample = false
        UnitIsUnit = function(a, b) return a == card.unit and b == "target" end
        fire("PLAYER_TARGET_CHANGED")
        local marked = card.targetMark:IsShown()
        UnitIsUnit = function() return false end
        fire("PLAYER_TARGET_CHANGED")
        UnitIsUnit = isUnit
        rawset(card, "sample", nil)
        assert(marked and not card.targetMark:IsShown(), "the target's party card not marked, or kept marked")
        PC.TogglePreview()
        PC.TogglePreview("off")
        -- (the raid-style party's target boxes faded, the player's and a fifth pet's, and the
        -- player's again after the game hides and shows it on a target change)
        local party = Frame("CompactPartyFrame")
        local me, pet = Frame("CompactPartyFrameMember1", party), Frame("CompactPartyFramePet5", party)
        me.selectionHighlight, pet.selectionHighlight = Frame(nil, me), Frame(nil, pet)
        party.memberUnitFrames, party.petUnitFrames = { me }, { pet }
        PC.Apply()
        assert(IF.Focus.Faded(pet.selectionHighlight), "a fifth pet's target box not faded")
        me.selectionHighlight:Hide()
        me.selectionHighlight:Show()
        CompactUnitFrame_UpdateSelectionHighlight(me)
        assert(IF.Focus.Faded(me.selectionHighlight), "the player's target box shown again unfaded")
    end },
    -- (the Wheel module: a wheel of each kind made, built and shown)
    { name = "wheel kinds", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local MW, KD = IF and IF.MyWheels, IF and IF.WheelKinds
        if not (MW and KD and IF.Menu) then return end
        local M = IF.Menu
        M.Open()
        M.SetTab("wheel")
        for _, kind in ipairs(KD.ORDER) do
            if #MW.List() >= MW.MAX then table.remove(MW.List(), 1) end
            local id = MW.Create(kind.key)
            IF.RingBuilders[MW.RingKey(id)]()
            MW.Page.key = MW.RingKey(id)
            for _, name in ipairs({ "RIGHT", "RT", "A", "Y", "X", "LEFT" }) do
                if not M.IsOpen() then M.Open("wheel") end
                M.Press(name)
            end
        end
        if KD.Equip then KD.Equip({ item = 1, slot = 13 }) end
        M.Close()
    end },
    -- (Immersion's buff row: no caps, its icons pushed together (overlapping at most) when all the
    -- auras don't fit in 3 lines at the size they were built with, their times hidden while too
    -- close; its lane from after the minion card (else the player frame) to the shown party cards,
    -- wrapping upward; the cooldowns' lane from the shown party cards' right edge)
    { name = "immersion buff row", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.BuffTimeline and IN.PartyCards and IN.HudLayout and IN.PartyPad) then return end
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local function Up(fn, want)
            for i = 1, 200 do
                local name, value = debug.getupvalue(fn, i)
                if not name then return end
                if name == want then return value, i end
            end
        end
        local ShowBuffs = Up(Up(IN.BuffTimeline.Apply, "Watch"), "ShowBuffs")
        local Container = Up(ShowBuffs, "Container")
        -- (made afresh, wherever login placed it)
        debug.setupvalue(Container, select(2, Up(Container, "container")), nil)
        debug.setupvalue(ShowBuffs, select(2, Up(ShowBuffs, "placedAt")), nil)
        local HL, s = IN.HudLayout, IN.Settings()
        local saved = { CreateFrame = CreateFrame, C_UnitAuras = rawget(_G, "C_UnitAuras"), UnitExists = UnitExists,
            size = HL.CooldownIconSize, w = rawget(UIParent, "__w"), partyX = s.partyX }
        local rec, measured, auras = { caps = {}, spacing = {} }, nil, { HELPFUL = 0, HARMFUL = 0 }
        CreateFrame = function(kind, ...)
            if kind ~= "AuraContainer" then return saved.CreateFrame(kind, ...) end
            local c = saved.CreateFrame("Frame", ...)
            c.AddAuraGroup = function(_, key, _, o)
                rec.caps[key], rec.size, rec.spacing[key] = o.maxFrameCount or "none", o.layout.elementWidth, o.layout.elementSpacing
                local b = saved.CreateFrame("Frame")
                local made = b.CreateFontString
                -- (the first a button makes: its time)
                b.CreateFontString = function(...)
                    local t = made(...)
                    rec.time = rec.time or t
                    return t
                end
                o.initializeFrame(b)
            end
            c.SetAuraGroupLayout = function(_, key, o) rec.spacing[key] = o.elementSpacing end
            c.SetFlowLayoutMaximumLineSize = function(_, n) rec.line = n end
            c.SetFlowLayoutGrowthDirection = function(_, _, v) rec.up = v == AnchorUtil.FlowDirection.Up end
            c.SetPoint = function(_, _, _, _, x) rec.x = x end
            return c
        end
        C_UnitAuras = { GetUnitAuraInstanceIDs = function(_, filter)
            if auras == "secret" then error("secret") end
            local ids = {}
            for i = 1, auras[filter] do ids[i] = i end
            return ids
        end }
        -- (the spacing both groups got, the same, or nil)
        local function spacing()
            return rec.spacing.buffs == rec.spacing.debuffs and rec.spacing.buffs or nil
        end
        HL.CooldownIconSize = function() return measured end
        UnitExists = function(unit) return unit == "party1" or unit == "party2" end
        UIParent.__w = 1920
        local minion, cards = _G.ImprovedForeverMinionCard1, {}
        for i = 1, 4 do
            local b = _G["ImprovedForeverPartyCard" .. i]
            b.SetPoint = function(self, _, _, _, x) self.__x = x end
            b.GetLeft = function(self) return UIParent:GetWidth() / 2 + self.__x end
            b.GetRight = function(self) return self:GetLeft() + self.cardW end
            b.__shown = false
            cards[i] = b
        end
        minion.__shown = false
        minion.GetRight = function() return 177 end
        s.partyX = 0
        -- (the cooldowns' lane: its near end, the party spells' diamond hidden)
        local cooldowns = Up(IN.BuffTimeline.Apply, "cooldowns")
        -- (the row's OnUpdate, or IF.Prof's wrapper round it)
        local onUpdate = cooldowns.holder:GetScript("OnUpdate")
        local Lane = (Up(onUpdate, "source") or Up(Up(onUpdate, "fn"), "source")).Lane
        local PP = IN.PartyPad
        saved.ppShown, PP.Shown = PP.Shown, function() return false end
        local ok, err = pcall(function()
            check(Lane() == 1152, "no cards: the cooldowns after a full row's half 164 + 28: " .. tostring(Lane()))
            -- (lane: the player frame's right 100 + 20 to 960 - a full row's half 164 - 28: 648)
            ShowBuffs(true)
            check(rec.size == 24 and rec.x == 120 and rec.line == 648 and rec.up, "the row built at 24, lane 120 + 648, wrapping up")
            check(rec.caps.buffs == "none" and rec.caps.debuffs == "none", "no caps: " .. tostring(rec.caps.buffs))
            check(spacing() == 10 and rec.time.__shown, "no auras: the normal spacing, times shown")
            -- (3 lines of 19 at 24 + 10: 57 fit; 60 make 20 a line: (648 - 480) / 19 = 8)
            auras.HELPFUL = 57
            ShowBuffs(true)
            check(spacing() == 10, "57 buffs fit 3 lines: the normal spacing: " .. tostring(spacing()))
            auras.HELPFUL = 60
            ShowBuffs(true)
            check(spacing() == 8 and rec.time.__shown, "60 buffs: pushed together to 8: " .. tostring(spacing()))
            measured = 55
            ShowBuffs(true)
            check(spacing() == 8, "the spacing follows the built size, not the measured one: " .. tostring(spacing()))
            -- (30 and 30: the line holding the gap 636 wide, still 20 a line)
            auras.HELPFUL, auras.HARMFUL = 30, 30
            ShowBuffs(true)
            check(spacing() == 8, "30 debuffs and 30 buffs: the gap between them counted: " .. tostring(spacing()))
            -- (40 a line: (648 - 960) / 39 = -8, the icons overlapping, their times hidden)
            auras.HELPFUL, auras.HARMFUL = 120, 0
            ShowBuffs(true)
            check(spacing() == -8 and not rec.time.__shown, "120 buffs: overlapping by 8, times hidden: " .. tostring(spacing()))
            auras.HELPFUL = 1000
            ShowBuffs(true)
            check(spacing() == -16, "far too many: two thirds of an icon hidden at most: " .. tostring(spacing()))
            auras = "secret"
            ShowBuffs(true)
            check(spacing() == -16, "auras unreadable: the last count kept: " .. tostring(spacing()))
            auras = { HELPFUL = 3, HARMFUL = 2 }
            ShowBuffs(true)
            check(spacing() == 10 and rec.time.__shown, "few again: the normal spacing, times back: " .. tostring(spacing()))
            minion.__shown = true
            ShowBuffs(true)
            check(rec.x == 197 and rec.line == 571, "a minion: the lane after its card: " .. tostring(rec.x))
            -- (two cards, 160 wide, centred 200 left: their left 680, the lane to 652)
            s.partyX = -200
            IN.PartyCards.Layout()
            cards[1].__shown, cards[2].__shown = true, true
            ShowBuffs(true)
            check(rec.line == 455, "two party cards moved left: the lane to their left edge: " .. tostring(rec.line))
            check(Lane() == 868, "two party cards moved left: the cooldowns from their right edge 840: " .. tostring(Lane()))
            UnitExists = function() return true end
            IN.PartyCards.Layout()
            cards[3].__shown, cards[4].__shown = true, true
            ShowBuffs(true)
            check(rec.line == 371, "four party cards: the lane shorter: " .. tostring(rec.line))
            check(Lane() == 952, "four party cards: the cooldowns from their right edge 924: " .. tostring(Lane()))
        end)
        CreateFrame, C_UnitAuras, UnitExists, HL.CooldownIconSize = saved.CreateFrame, saved.C_UnitAuras, saved.UnitExists, saved.size
        PP.Shown = saved.ppShown
        UIParent.__w, s.partyX = saved.w, saved.partyX
        check(ok, err)
    end },
    -- (the threat meter right of the party, the cooldowns after it; too little room left them: over their row)
    { name = "threat meter beside the cooldowns", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN, TM = IF and IF.Interface, IF and IF.ThreatMeter
        if not (TM and IN and IN.BuffTimeline and IN.PartyCards and IN.GamepadBar) then return end
        local PC, BT, GB = IN.PartyCards, IN.BuffTimeline, IN.GamepadBar
        local meter = _G.ImprovedForeverThreatMeter
        local saved = { PC.RowRight, PC.RightOfParty, BT.CooldownRow, GB.Rect, meter.__shown }
        local x, y
        meter.SetPoint = function(_, _, _, _, px, py) x, y = px, py end
        PC.RowRight = function() return 700, 42 end
        PC.RightOfParty = function() return 760 end
        GB.Rect = function() return 1500 end
        meter.__shown = true
        local far = 1460
        BT.CooldownRow = function() return far, 34, 100 end
        -- (meter 776 to 946, the cooldowns from 962 to 1460: room for 14)
        local ok, err = pcall(function()
            assert(TM.PlaceLow(IN) and x == 776 and y == 42 and TM.LowRight() == 946,
                "room left: the meter beside the party, bottoms level: " .. tostring(y))
            -- (the cooldowns' lane: after the meter, 946 + 28)
            local function Up(fn, want)
                for i = 1, 200 do
                    local name, value = debug.getupvalue(fn, i)
                    if not name then return end
                    if name == want then return value end
                end
            end
            local onUpdate = Up(BT.Apply, "cooldowns").holder:GetScript("OnUpdate")
            local Lane = (Up(onUpdate, "source") or Up(Up(onUpdate, "fn"), "source")).Lane
            assert(Lane() == 974, "the cooldowns not after the meter: " .. tostring(Lane()))
            far = 1050
            assert(TM.PlaceLow(IN) and x == 776 and y == 100 and TM.LowRight() == nil,
                "too little room left: the meter over the cooldowns: " .. tostring(y))
            BT.CooldownRow = function() return nil end
            assert(TM.PlaceLow(IN) and y == 42 and TM.LowRight() == 946, "cooldowns hidden: beside the party")
        end)
        PC.RowRight, PC.RightOfParty, BT.CooldownRow, GB.Rect, meter.__shown = unpack(saved)
        rawset(meter, "SetPoint", nil)
        assert(ok, err)
    end },
    -- (party casting: L1 held, the D-pad picks member 1 to 4 and the face buttons X, Y, B, A cast slot 1 to 4 on
    -- it; a tank's picked card names what the casts go on)
    { name = "party pad: pick a member, cast four slots", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        local PP = IN and IN.PartyPad
        local layer = rawget(_G, "ImprovedForeverPartyLayer")
        if not (PP and layer and PP.TargetLine and PP.Apply) then return end
        local names = { "GetBindingKey", "strsub", "IsInGroup", "UnitExists", "UnitCanAttack", "UnitIsDead", "UnitName" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
        local settings, focus, picked = IN.Settings(), IN.PartyCards.Focus, layer:GetAttribute("picked")
        local had = settings.partyPad
        local ok, err = pcall(function()
            rawset(_G, "GetBindingKey", function(action) return "KEY:" .. action end)
            rawset(_G, "strsub", string.sub)
            local Keys = Up(Up(PP.Apply, "Bind", 0), "Keys", 0)
            assert(Keys, "no Keys")
            Keys()
            for member = 1, 4 do
                for slot = 1, 4 do layer:SetAttribute("text" .. member .. "-" .. slot, "m" .. member .. "s" .. slot) end
            end
            local binds, cleared = {}, 0
            local self = { GetAttribute = function(_, k) return layer:GetAttribute(k) end,
                SetAttribute = function(_, k, v) layer:SetAttribute(k, v) end,
                SetBindingClick = function(s, _, key, target, button)
                    binds[key] = (target == s and "layer" or target) .. ":" .. button
                end,
                ClearBindings = function() cleared = cleared + 1 end,
                GetFrameRef = function(_, n) return rawget(_G, "ImprovedForeverParty" .. n:gsub("^%l", string.upper)) end }
            local run = assert(loadstring("local self, button, down = ...\n" .. layer:GetAttribute("_onclick")))
            run(self, "LeftButton", true)
            -- (left, up, right, down pick 1 to 4; X, Y, B, A (bar places 5 to 8) are slots 1 to 4)
            local want = { ["KEY:GAMEPADACTIONBUTTON1"] = "layer:pick1", ["KEY:GAMEPADACTIONBUTTON2"] = "layer:pick2",
                ["KEY:GAMEPADACTIONBUTTON3"] = "layer:pick3", ["KEY:GAMEPADACTIONBUTTON4"] = "layer:pick4",
                ["KEY:GAMEPADACTIONBUTTON5"] = "ImprovedForeverPartySlot1:LeftButton",
                ["KEY:GAMEPADACTIONBUTTON6"] = "ImprovedForeverPartySlot2:LeftButton",
                ["KEY:GAMEPADACTIONBUTTON7"] = "ImprovedForeverPartySlot3:LeftButton",
                ["KEY:GAMEPADACTIONBUTTON8"] = "ImprovedForeverPartySlot4:LeftButton" }
            for key, target in pairs(want) do assert(binds[key] == target, key .. " bound to " .. tostring(binds[key])) end
            assert(layer:GetAttribute("held") == true, "L1 down not held")
            run(self, "pick3", true)
            for slot = 1, 4 do
                local text = _G["ImprovedForeverPartySlot" .. slot]:GetAttribute("macrotext")
                assert(text == "m3s" .. slot, "slot " .. slot .. " after picking member 3: " .. tostring(text))
            end
            run(self, "LeftButton", false)
            assert(cleared == 1 and layer:GetAttribute("held") == false, "L1 up did not clear the bindings")

            -- the tank's target line
            settings.partyPad = true
            rawset(_G, "IsInGroup", function() return true end)
            IN.PartyCards.Focus = function() return "tank" end
            local foe = { exists = true, attack = true, dead = false }
            rawset(_G, "UnitExists", function(u) return u ~= "party3target" or foe.exists end)
            rawset(_G, "UnitCanAttack", function() return foe.attack end)
            rawset(_G, "UnitIsDead", function() return foe.dead end)
            rawset(_G, "UnitName", function(u) return u == "party3target" and "Boss" or "Ally3" end)
            assert(PP.Member() == 3, "member picked: " .. tostring(PP.Member()))
            assert(PP.TargetLine(3) == "on Boss", "a living enemy: " .. tostring(PP.TargetLine(3)))
            foe.dead = true
            assert(PP.TargetLine(3) == "on Ally3", "a dead enemy: " .. tostring(PP.TargetLine(3)))
            foe.dead, foe.attack = false, false
            assert(PP.TargetLine(3) == "on Ally3", "a friendly target: " .. tostring(PP.TargetLine(3)))
            foe.attack, foe.exists = true, false
            assert(PP.TargetLine(3) == "on Ally3", "no target: " .. tostring(PP.TargetLine(3)))
            foe.exists = true
            assert(PP.TargetLine(2) == nil, "a member not picked has a line")
            IN.PartyCards.Focus = function() return "healer" end
            assert(PP.TargetLine(3) == nil, "a healer's card has a target line")
        end)
        settings.partyPad, IN.PartyCards.Focus = had, focus
        layer:SetAttribute("picked", picked)
        for _, n in ipairs(names) do rawset(_G, n, saved[n]) end
        for slot = 1, 4 do _G["ImprovedForeverPartySlot" .. slot]:SetAttribute("macrotext", nil) end
        if not ok then error(err, 0) end
    end },
    -- (the Immersion module: its settings filled once)
    { name = "immersion settings", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN = IF and IF.Interface
        if not IN then return end
        local s = IN.Settings()
        IF.db.plateLog = {}
        assert(s.player == true and IN.Settings() == s and IF.db.plateLog, "Settings: not filled once")
        IF.db.plateLog = nil
    end },
    -- (/if perf: a handler timed, a focus change and the events since in the timeline, every
    -- addon's spikes and each of ours, all in the saved log)
    { name = "perf", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local function check(ok, msg) if not ok then error(msg, 0) end end
        -- (each metric read counts up, so every loaded addon gains frames over 5 ms during the run)
        local reads, profiler = 0, rawget(_G, "C_AddOnProfiler")
        C_AddOnProfiler = { IsEnabled = function() return true end,
            GetAddOnMetric = function() reads = reads + 1; return reads end }
        local addOns = C_AddOns
        local names = { "Spiky", "ImprovedForever" }
        C_AddOns = setmetatable({ GetNumAddOns = function() return 2 end, IsAddOnLoaded = function() return true end,
            GetAddOnInfo = function(i) return names[i] end }, { __index = addOns })
        local after = C_Timer.After
        local report
        C_Timer.After = function(_, fn) report = fn end
        IF.RunCommand("perf 2")
        C_Timer.After = after
        IF.Prof("check", function() end)()
        fire("UPDATE_BINDINGS")
        fire("CVAR_UPDATE", "GamePadEmulateShift", "PADLSHOULDER")
        IF.Binds.FocusChanged()
        report()
        C_AddOns = addOns
        rawset(_G, "C_AddOnProfiler", profiler)
        local has = {}
        for _, line in ipairs(IF.db.perfLog or {}) do
            if line:find("^check: .*slowest call") then has.row = true end
            -- (every call takes 0 here: any handler may head the slowest)
            if line == "slowest single calls:" then has.slowest = true end
            if line:find("^addon ImprovedForever: ") then has.addon = true end
            if line:find("^addons with frames over 5 ms: .*Spiky %d") then has.spikes = true end
            if line:find("^focus: overrides: ") then has.part = true end
            if line:find("focus changed, in game .* ms %(since last: CVAR_UPDATE GamePadEmulateShift 1, UPDATE_BINDINGS 1%)") then
                has.note = true
            end
        end
        check(has.row and has.slowest, "perf: a handler's row or its slowest call missing")
        check(has.addon and has.spikes, "perf: our addon's figure or the addons' spikes missing")
        check(has.part and has.note, "perf: the focus change's parts or its timeline line missing")
    end },
    -- (Immersion's pad bar: a tile left empty drops its whole cooldown, the global one's too)
    { name = "immersion pad tile cooldown cleared", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        local GB = IN and IN.GamepadBar
        if not GB then return end
        local cleared = false
        local b = { gcdStart = 5, cdDuration = 2, cdUntil = 3, cdDoneAt = 4,
            cooldown = { Clear = function() cleared = true end } }
        GB.ClearCooldown(b)
        assert(cleared and not (b.gcdStart or b.cdDuration or b.cdUntil or b.cdDoneAt),
            "an emptied tile kept a cooldown")
    end },
    -- (a recipe's colour and chance of a point: 2329 turns yellow at 55,
    -- grey at 95; -1 has no grey, -2 a yellow above its grey)
    { name = "profession colours", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local PR = IF and IF.Professions
        if not (PR and PR.Color) then return end
        local trivial = IF.RecipeData.trivial
        trivial[-1], trivial[-2] = { 10, 0 }, { 320, 310 }
        local function is(want, wantChance, ...)
            local color, chance = ...
            assert(color == want and chance == wantChance,
                ("%s, %s: want %s, %s"):format(tostring(color), tostring(chance), tostring(want), tostring(wantChance)))
        end
        is("orange", 1, PR.Color(2329, 54))
        is("yellow", 1, PR.Color(2329, 55))
        is("yellow", 0.6, PR.Color(2329, 71))
        is("green", 0.5, PR.Color(2329, 75))
        is("grey", 0, PR.Color(2329, 95))
        is(nil, nil, PR.Color(-1, 50))
        is("orange", 1, PR.Color(-2, 309))
        is("grey", 0, PR.Color(-2, 310))
        is("orange", 1, PR.Color(2329, 75, 0))
        is("yellow", 0.5, PR.Color(2329, 75, 1))
        is("green", nil, PR.Color(2329, 100, 2))
        is("grey", 0, PR.Color(-1, 50, 3))
        -- (orange 54: 1; yellow 55..94: 40/40 .. 40/1; grey: 0)
        local want = 1
        for s = 55, 94 do want = want + 1 / ((95 - s) / 40) end
        assert(PR.CraftsToGrey(2329, 54) == math.ceil(want), "crafts to grey from 54")
        assert(PR.CraftsToGrey(2329, 95) == 0 and PR.CraftsToGrey(-1, 5) == nil, "crafts to grey: grey, unknown")
        trivial[-1], trivial[-2] = nil, nil
    end },
    -- (a profession's recipes not learned: trainer, recipe, later; each by its rank, the unknown ones last)
    { name = "learn list", fn = function()
        local GD = rawget(_G, "ImprovedForever").GameData
        assert(GD and GD.LearnList, "no learn list")
        local was = { Recipes = GD.Recipes, PlayerSkills = GD.PlayerSkills, Character = GD.Character,
            Trainers = GD.Trainers, TrainerAsks = GD.TrainerAsks }
        local trainerOf = { [1001] = true, [1003] = true, [1005] = true, [1006] = true }
        local asks = { [1001] = 50, [1002] = 40, [1003] = 70, [1004] = 30, [1006] = 20 }
        local me = { opened = { [165] = true }, learned = { [1006] = 165 } }
        local ok, err = pcall(function()
            GD.Recipes = function() return { rows = {
                [1001] = { 165, 0, 1, 0 }, [1002] = { 165, 0, 1, 777 }, [1003] = { 165, 0, 1, 0 },
                [1004] = { 165, 0, 1, 0 }, [1005] = { 165, 0, 1, 0 }, [1006] = { 165, 0, 1, 0 },
                [1007] = { 171, 0, 1, 0 } } } end
            GD.PlayerSkills = function() return { [165] = 60 } end
            GD.Character = function() return me end
            GD.Trainers = function(spell) return trainerOf[spell] and { 5 } or {} end
            GD.TrainerAsks = function(spell) return asks[spell] end
            local function spells(group)
                local out = {}
                for i, r in ipairs(group) do out[i] = r.spell end
                return table.concat(out, ",")
            end
            local list = GD.LearnList(165)
            assert(list.opened, "an opened profession has no groups")
            assert(spells(list.trainer) == "1001", "trainer group: " .. spells(list.trainer))
            assert(spells(list.recipe) == "1002,1004", "recipe group: " .. spells(list.recipe))
            assert(spells(list.later) == "1003,1005", "later group: " .. spells(list.later))
            GD.NoteLearned(1001)
            GD.NoteLearned(1007)
            assert(spells(GD.LearnList(165).trainer) == "", "a recipe just learned leaves the list")
            assert(me.learned[1007] == nil, "an unopened profession's recipe is noted")
            me.opened = {}
            assert(GD.LearnList(165).opened == false, "an unopened profession lists recipes")
        end)
        GD.Recipes, GD.PlayerSkills, GD.Character = was.Recipes, was.PlayerSkills, was.Character
        GD.Trainers, GD.TrainerAsks = was.Trainers, was.TrainerAsks
        if not ok then error(err, 0) end
    end },
    -- (the card's auction line for an output with a stored price ends with its age)
    { name = "profession card auction price", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local PR, A = IF and IF.Professions, IF and IF.Auction
        if not (PR and PR.CardLines and A and IF.Recipes and IF.Recipes.Craftable) then return end
        A.Store("H").items[999002] = { [A.Today()] = "150:5" }
        A.Store("H").seenAt = A.Store("H").seenAt or {}
        A.Store("H").seenAt[999002] = time() - 60
        local house, money = A.house, rawget(_G, "GetMoneyString")
        A.house, _G.GetMoneyString = "H", function(c) return c .. "c" end
        local ok, text = pcall(PR.CardLines, { recipeID = 2329, reagents = {}, makes = 1, output = 999002 }, 50)
        A.house, _G.GetMoneyString = house, money
        A.Store("H").items[999002], A.Store("H").seenAt[999002] = nil, nil
        assert(ok, "card lines errored: " .. tostring(text))
        assert(text:find("At the auction house:|r [^\n]* min$"), "card auction line without its age: " .. text)
    end },
    -- (a trainer's service by its name and a recipe item: the recipe's cost and what it brings, no craftable count)
    { name = "profession card learning", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local PR = IF and IF.Professions
        if not (PR and PR.Bundled) then return end
        local GD, card = IF.GameData, _G.ImprovedForeverProfessionCard
        local names = { "ClassTrainerFrame", "C_Trainer", "GetTrainerServiceInfo", "GetTrainerSelectionIndex", "C_Spell",
            "GetMoneyString", "Enum", "ProfessionsFrame", "GameTooltip", "ClassTrainer_SetSelection" }
        local was = {}
        for _, n in ipairs(names) do was[n] = rawget(_G, n) end
        local skills, secret, service = GD.PlayerSkills, IF.Secret, "Spell 2158"
        local ok, err = pcall(function()
            local trainer = CreateFrame("Frame")
            trainer.__shown = true
            trainer.IsShown = function() return true end
            _G.ClassTrainerFrame, _G.ProfessionsFrame = trainer, false
            _G.C_Trainer = { GetTrainerType = function() return 2 end }
            _G.Enum = setmetatable({ TrainerType = { Tradeskills = 2 } }, { __index = was.Enum })
            _G.GetTrainerSelectionIndex = function() return 3 end
            _G.GetTrainerServiceInfo = function(i) return i == 3 and service or nil end
            _G.C_Spell = { GetSpellName = function(id) return "Spell " .. id end }
            _G.GetMoneyString = function(c) return c .. "c" end
            IF.Secret = function() return false end
            GD.PlayerSkills = function() return { [165] = 60 } end
            local shown
            card.Show, card.Hide = function() shown = true end, function() shown = false end
            PR.RefreshCard()
            assert(shown, "no card for a trainer's recipe")
            service = "Journeyman"
            PR.RefreshCard()
            assert(shown == false, "a card for a service that is no recipe")
            local recipe = PR.Bundled(2158)
            assert(recipe.output == 2307 and #recipe.reagents == 2 and recipe.reagents[1].per == 7, "the bundled recipe")
            local text = PR.CardLines(recipe, 60)
            assert(text:find("Reagents per craft:", 1, true) and text:find("At the auction house:", 1, true)
                and not text:find("You can make", 1, true), "a trainer's lines: " .. text)
            assert(not PR.CardLines(recipe, nil):find("Chance", 1, true), "a chance without the profession")
            local lines = {}
            _G.GameTooltip = { AddLine = function(_, t) lines[#lines + 1] = t end }
            PR.RecipeTip(_G.GameTooltip, { id = 2406 })
            assert(lines[1] == "Makes: Spell 2158" and #lines >= 3, "a recipe item's tooltip: " .. table.concat(lines, " / "))
            lines = {}
            PR.RecipeTip(_G.GameTooltip, { id = 2318 })
            assert(#lines == 0, "lines on an item that teaches nothing")
        end)
        card.Show, card.Hide = nil, nil
        GD.PlayerSkills, IF.Secret = skills, secret
        for _, n in ipairs(names) do rawset(_G, n, was[n]) end
        if not ok then error(err, 0) end
    end },
    -- (an item's trend: its last day against the median of the days before)
    { name = "auction trend", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local history = A.History
        local function days(...)
            local list = {}
            for i, m in ipairs({ ... }) do list[i] = { day = i, lowest = m } end
            A.History = function() return list end
        end
        days(100, 100, 100, 112)
        assert(A.TrendText(1):find("rising +12%", 1, true), "rising")
        assert(A.TrendText(1, true) == "|cff5fd35f+12%|r", "short rising: " .. A.TrendText(1, true))
        days(100, 90, 110, 92)
        assert(A.TrendText(1):find("falling -8%", 1, true), "falling")
        assert(A.TrendText(1, true) == "|cffff5f5f-8%|r", "short falling: " .. A.TrendText(1, true))
        days(100, 100, 100, 104)
        assert(A.TrendText(1):find("steady +4%", 1, true), "within 5%")
        assert(A.TrendText(1, true) == "|cff9d917a+4%|r", "short steady: " .. A.TrendText(1, true))
        days(100, 100, 150)
        assert(A.TrendText(1) == nil, "too few days")
        A.History = history
    end },
    -- (bargains: listings at least the share under the lowest of the usual low, the average sold and the next one)
    { name = "auction bargains", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local A = IF and IF.Auction
        if not A then return end
        local prices, s = A.Store(), A.Settings()
        local share, history, sold, watched = s.bargainShare, A.History, prices.sold, prices.watched
        -- (watched a minute: whatever it sells, it sells at once)
        prices.watched = { [A.Today()] = 60 }
        s.bargainCut = 90
        assert(A.Settings().bargainCut == nil, "an old save's bargainCut is dropped")
        local at, today, lows = 0, A.Today(), nil
        A.History = function()
            local list = {}
            for i, low in ipairs(lows) do list[i] = { day = today - #lows + i, lowest = low } end
            return list
        end
        -- (image: its listings; days: the lowest of the days, today's last; units and copper sold yesterday)
        local function Known(image, days, units, copper)
            at, lows = at + 1, days
            prices.sold = { [-9] = { [today - 1] = units .. ":" .. copper } }
            prices.image = { at = at, owners = {}, items = { [-9] = image } }
            return A.Bargains()
        end
        local ok, err = pcall(function()
            s.bargainShare = 30
            local up = "0,2,0,100,3;0,3,0,180,3;0,1,0,95,3;0,4,0,480,3"      -- 2 at 50, 3 at 60, 1 at 95, 4 at 120
            local b = Known(up, { 110, 100, 130, 1 }, 10, 900)
            assert(#b == 1 and b[1].against == "sold" and b[1].sells == 90 and b[1].usual == 110 and b[1].soldUnits == 10,
                "not by the average sold")
            assert(b[1].minPrice == 50 and b[1].totalQuantity == 5 and b[1].next == 95 and #b[1].after == 2, "its listings")
            assert(b[1].limit == 63 and A.BargainLimit(-9) == 63 and A.BargainAgainst(-9, 63) == 90
                and not A.BargainAgainst(-9, 64), "limit")
            assert(b[1].gain == math.floor(90 * 5 * (1 - A.Cut()) - 280), "gain: " .. b[1].gain)
            b = Known(up, { 80, 88, 90, 1 }, 10, 900)
            assert(b[1].against == "usual low" and b[1].sells == 88, "not by the usual low")
            b = Known("0,1,0,20,3;0,1,0,80,3", { 90, 90, 90, 1 }, 10, 900)
            assert(b[1].against == "next" and b[1].sells == 80 and b[1].totalQuantity == 1, "not by the next listing")
            assert(#Known("0,1,0,20,3", { 90, 90, 90, 1 }, 10, 900) == 1, "one listing alone, its price known")
            -- (30% under is one, 29% not; too little known is none)
            assert(#Known("0,1,0,70,3", { 100, 100, 100, 1 }, 10, 1000) == 1, "30% under")
            assert(#Known("0,1,0,71,3", { 100, 100, 100, 1 }, 10, 1000) == 0 and not A.BargainAgainst(-9, 71)
                and not A.BargainLimit(-9), "29% under is a bargain")
            assert(#Known("0,1,0,20,3;0,1,0,100,3", { 100, 100, 1 }, 10, 1000) == 0, "two days known")
            assert(#Known("0,1,0,20,3;0,1,0,100,3", { 100, 100, 100, 1 }, 4, 400) == 0, "four seen sold")
            -- (its lowest known: the listings read only when it can be a bargain)
            for low, found in pairs({ [50] = 1, [64] = 0 }) do
                Known(up, { 110, 100, 130, 1 }, 10, 900)
                prices.image = { at = at, owners = {}, items = prices.image.items, lows = { [-9] = low } }
                assert(#A.Bargains() == found, "by its lowest, " .. low)
            end
            -- (its lowest browsed since: made again)
            Known(up, { 110, 100, 130, 1 }, 10, 900)
            A.BrowseHouse({ { itemKey = { itemID = -9 }, minPrice = 80, totalQuantity = 1 } })
            assert(#A.Bargains() == 0, "dearer in the browse, still a bargain")
            prices.browsed, prices.browsedAll = nil, nil
            -- (the scale: what it costs and sells for always named, no two texts over each other, all inside)
            local BY = IF.AuctionBuy
            if BY and BY.Scale then
                for _, case in ipairs({ { 50, 90, 110, 95 }, { 1, 3, 3, 3 }, { 85, 90, 90, 90 }, { 1, 1000, 1000000, 1001 },
                    { 60, 90, 88, 91 }, { 1, 100, 199, 150 } }) do
                    local r = { minPrice = case[1], sells = case[2], against = "sold", sold = case[2], usual = case[3], next = case[4],
                        under = { { case[1], 9 } }, after = { { case[4], 1 } } }
                    for _, width in ipairs({ 30, 70 }) do
                        local scale = BY.Scale(r, function() return width end)
                        assert(scale.marks[1].left and scale.marks[2].left and scale.marks[1].x <= scale.marks[2].x, "a mark unnamed")
                        assert(scale.bars[1].good and scale.bars[1].h == 14, "the bargain's bar")
                        local last
                        for _, m in ipairs(scale.marks) do assert(m.x >= 0 and m.x <= 188, "a mark outside") end
                        table.sort(scale.marks, function(x, y) return (x.left or 999) < (y.left or 999) end)
                        for _, m in ipairs(scale.marks) do
                            if m.left then
                                assert(m.left >= (last or 0) and m.left + m.w <= 190, "texts over each other or outside")
                                last = m.left + m.w
                            end
                        end
                    end
                end
            end
        end)
        s.bargainShare, A.History, prices.sold, prices.image, prices.watched = share, history, sold, nil, watched
        prices.browsed, prices.browsedAll = nil, nil
        prices.items[-9] = nil
        if not ok then error(err, 0) end
    end },
    -- (a saved "market" start becomes "undercut")
    { name = "auction pricing migration", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local settings = A.Settings()
        local was = settings.pricing
        settings.pricing = "market"
        local now = A.Settings().pricing
        settings.pricing = was
        assert(now == "undercut", "a saved market start stays: " .. tostring(now))
        assert(#A.PRESETS == 2 and A.PRESETS[1] == "undercut" and A.PRESETS[2] == "match", "presets")
    end },
    -- (the store: a day's "lowest:qty", the time it was seen, old days shortened once at login)
    { name = "auction lowest price store", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local db, house = ImprovedForeverAuctionDB, A.house
        A.house = "A"
        local prices = A.Store()
        local timeFn, lowestOnly, seenAt = time, db.lowestOnly, prices.seenAt
        local base = timeFn()
        local clock = base
        time = function() return clock end
        local ok, err = pcall(function()
            local today = A.Today()
            -- (a scan's listings: the lowest and the units, the time per item, again at another time)
            A.Record(-91, 70, 6)
            assert(prices.items[-91][today] == "70:6" and prices.seenAt[-91] == base, "a day: lowest:qty and the time")
            clock = base + 500
            assert(A.Record(-91, 70, 6) == false and prices.seenAt[-91] == base + 500, "seen again: the time moves, no change")
            -- (the price and its time; the net: 100 at the Alliance house less its 5% cut)
            local lowest, at = A.Price(-91)
            assert(lowest == 70 and at == base + 500, "Price: " .. tostring(lowest) .. ", " .. tostring(at))
            prices.seenAt[-91] = nil
            assert(select(2, A.Price(-91)) == today * 86400, "old data: the start of the day")
            A.Record(-92, 100, 1)
            assert(A.UnitNet(-92) == 95, "the lowest less the cut: " .. tostring(A.UnitNet(-92)))
            -- (login: the old forms shortened once)
            prices.items[-93] = { [today] = "5:7:3:f", [today - 1] = "8:9:2", [today - 2] = "-", [today - 3] = "4:6" }
            prices.seenAt[-93] = 1
            db.lowestOnly = nil
            A.Prune()
            local d = prices.items[-93]
            assert(d[today] == "5:3" and d[today - 1] == "8:2" and d[today - 2] == "-" and d[today - 3] == "4:6",
                "shortened: " .. tostring(d[today]) .. " " .. tostring(d[today - 1]))
            assert(db.lowestOnly == true, "done once")
            d[today] = "5:7:3"
            A.Prune()
            assert(d[today] == "5:7:3", "not again")
            -- (an item left with no days loses its time)
            prices.items[-93] = { [today - 400] = "1:1" }
            A.Prune()
            assert(prices.items[-93] == nil and prices.seenAt[-93] == nil, "the time of a gone item")
        end)
        time = timeFn
        A.house = house
        db.lowestOnly, prices.seenAt = lowestOnly, seenAt
        for id = -93, -91 do prices.items[id] = nil end
        if not ok then error(err, 0) end
    end },
    -- (prices kept under no realm name join the named realm's, house by house; a realm kept before
    -- the houses: into the player's faction's; a day is its last whole view)
    { name = "auction realm and day", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        A.Store()
        local db = ImprovedForeverAuctionDB
        local replicateAt = db.replicateAt
        db.replicateAt = 5
        local realms = {
            [""] = { scannedAt = 20, items = { [1] = { [5] = "a", [6] = "b" }, [2] = { [6] = "c" } },
                myPrices = { [1] = 10 }, bargains = {}, replicateAt = 30, seenAt = { [1] = 500, [2] = 400 } },
            R = { houses = { A = { scannedAt = 10, items = { [1] = { [4] = "x", [5] = "y" } },
                myPrices = { [1] = 5, [3] = 7 }, seenAt = { [1] = 900, [3] = 300 } }, N = { items = { [9] = { [1] = "n" } } } }, lastHouse = "N" },
        }
        assert(A.Adopt(realms, "R"), "the player's faction known")
        local R, H = realms.R, realms.R.houses.A
        assert(realms[""] == nil, "the unnamed bucket kept")
        assert(H.items[1][4] == "x" and H.items[1][5] == "a" and H.items[1][6] == "b" and H.items[2][6] == "c",
            "a day lost or the older scan won")
        assert(H.myPrices[1] == 10 and H.myPrices[3] == 7 and H.scannedAt == 20 and H.bargains == nil, "merge")
        assert(H.seenAt[1] == 900 and H.seenAt[2] == 400 and H.seenAt[3] == 300, "the newer time of a price kept")
        assert(R.houses.N.items[9][1] == "n" and R.lastHouse == "N" and R.items == nil, "another house touched")
        -- (an unnamed realm's sales add up, its newer image stays)
        realms[""] = { relistRule = true, houses = { N = { items = {}, sold = { [9] = { [1] = 2 } }, watched = { [1] = 60 },
            image = { at = 9, owners = {}, items = {} } } } }
        R.houses.N.sold, R.houses.N.image = { [9] = { [1] = 3 } }, { at = 5, owners = {}, items = {} }
        assert(A.Adopt(realms, "R"), "adopted")
        local N = R.houses.N
        assert(N.sold[9][1] == 5 and N.watched[1] == 60 and N.image.at == 9, "sales lost")
        assert(db.replicateAt == 30, "the scan limit not the account's")
        -- (the realm in use, as kept before the houses)
        local current = A.Store()
        local name, kept
        for n, realm in pairs(db.realms) do
            for _, prices in pairs(realm.houses or {}) do if prices == current then name = n end end
        end
        kept, db.realms[name] = db.realms[name], { items = { [-6] = { [1] = "1:1" } }, scannedAt = 3,
            myPrices = { [-6] = 2 }, replicateAt = 40 }
        assert(A.Store("A").items[-6][1] == "1:1" and A.Store("A").myPrices[-6] == 2, "not migrated")
        assert(db.realms[name].items == nil and db.replicateAt == 40, "the old fields kept")
        db.realms[name], db.replicateAt = kept, replicateAt
        A.Record(-9, 50, 3)
        A.Record(-9, 80, 2)
        assert(select(2, A.Latest(-9)) == 80, "the day's lowest kept over its last view")
        A.Record(-9)
        assert(A.NoneListed(-9) and A.Latest(-9) == nil, "none listed")
        A.Store().items[-9] = nil
        -- (an answer with no listings, after a full scan made the image)
        local AH, got = C_AuctionHouse, false
        local full, num, ready = AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults,
            AH.IsThrottledMessageSystemReady
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.HasFullCommoditySearchResults = function() return true end
        AH.GetNumCommoditySearchResults = function() return 0 end
        A.Store().image = { at = 1, owners = {}, items = {} }
        -- (empty: answered only once no more came for a moment, the search's poller)
        local poller
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            for i = 1, 60 do
                local name = fn and debug.getupvalue(fn, i)
                if not name then break end
                if name == "WatchTick" then poller = fn end
            end
        end
        local getTime, now = GetTime, GetTime()
        GetTime = function() return now end
        A.Search(-9, true, nil, function(l) got = l end)
        fire("COMMODITY_SEARCH_RESULTS_UPDATED", -9)
        local early = got
        now = now + 1
        poller()
        GetTime = getTime
        assert(early == false, "an empty answer taken at once (more may come)")
        AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults = full, num
        AH.IsThrottledMessageSystemReady = ready
        A.Store().image = nil
        assert(type(got) == "table" and #got == 0 and A.NoneListed(-9), "an empty answer not taken as none listed")
        A.Store().items[-9] = nil
        -- (no event at all, none in and not "full": empty, no more asked for, a gone item's)
        local more, asked = AH.RequestMoreCommoditySearchResults, 0
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.HasFullCommoditySearchResults = function() return false end
        AH.GetNumCommoditySearchResults = function() return 0 end
        AH.RequestMoreCommoditySearchResults = function() asked = asked + 1 end
        got = false
        GetTime = function() return now end
        A.Search(-9, true, nil, function(l) got = l end)
        now = now + 1.1
        poller()
        now = now + 0.5
        poller()
        GetTime = getTime
        AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults = full, num
        AH.IsThrottledMessageSystemReady, AH.RequestMoreCommoditySearchResults = ready, more
        A.Store().items[-9] = nil
        assert(asked == 0 and type(got) == "table" and #got == 0, "an unanswered search asked for more: " .. asked)
    end },
    -- (the house from its auctioneer's faction, none: the player's; the neutral one's cut 15%)
    { name = "auction house and cut", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local exists, faction, price = UnitExists, UnitFactionGroup, A.Price
        local npc
        UnitExists = function(unit) return unit ~= "npc" or npc ~= false end
        UnitFactionGroup = function(unit) if unit == "npc" then return npc or nil end return "Horde" end
        A.Price = function() return 100 end
        local function Open(who, record)
            npc = who
            fire("AUCTION_HOUSE_SHOW")
            if record then A.Record(-7, 40, 1) end
            local house, cut, net, seen = A.House(), A.Cut(), A.UnitNet(1), A.Latest(-7)
            fire("AUCTION_HOUSE_CLOSED")
            return house, cut, net, seen
        end
        A.Store()
        local realms = ImprovedForeverAuctionDB.realms
        local function Forget()
            A.house = nil
            for _, realm in pairs(realms) do
                realm.lastHouse = nil
                for _, prices in pairs(realm.houses or {}) do prices.items[-7] = nil end
            end
        end
        Forget()
        local ok, err = pcall(function()
            assert(A.House() == "H" and A.Cut() == 0.05, "before any visit: the player's faction's")
            local house, cut, net, seen = Open("Alliance", true)
            assert(house == "A" and cut == 0.05 and net == 95 and seen, "an Alliance auctioneer")
            house, cut, net, seen = Open(nil)
            assert(house == "N" and cut == 0.15 and net == 85, "a goblin auctioneer")
            assert(seen == nil, "the Alliance house's prices at the neutral one")
            assert(A.House() == "N" and A.Floor(85) == 100, "closed: the last house kept")
            A.house = nil
            assert(A.House() == "N", "the last house not kept over a reload")
            assert(Open(false) == "H", "no auctioneer: the player's faction's")
        end)
        UnitExists, UnitFactionGroup, A.Price = exists, faction, price
        Forget()
        if not ok then error(err, 0) end
    end },
    -- (a house without copper rounds to silver, never under the vendor floor)
    { name = "auction price over the vendor floor", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH = C_AuctionHouse
        local copper, price, house = AH.SupportsCopperValues, A.Price, A.house
        AH.SupportsCopperValues = function() return false end
        A.Price = function() return nil end
        A.house = "N"
        local ok, err = pcall(function()
            -- (floor: 1049 / 0.85 = 1235; undercut 1200 - 1 = 1199, rounded down to 1200 under it)
            local asked = A.Suggest(-71, { { unit = 1200, count = 5, own = 0 } }, 1049)
            assert(asked >= 1235 and asked % 100 == 0, "under the vendor floor: " .. tostring(asked))
            A.SetMyPrice(-71, 1000)
            asked = A.Suggest(-71, { { unit = 1200, count = 5, own = 0 } }, 1049)
            assert(asked >= 1235, "the last price set by hand under the vendor floor: " .. tostring(asked))
        end)
        AH.SupportsCopperValues, A.Price, A.house = copper, price, house
        if A.Store("N").myPrices then A.Store("N").myPrices[-71] = nil end
        if not ok then error(err, 0) end
    end },
    -- (gone from today's full scan: none listed, its prices kept; bargains from a browse alone)
    { name = "auction none listed and bargains without a scan", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local prices = A.Store()
        local image, browsed, all = prices.image, prices.browsed, prices.browsedAll
        local ok, err = pcall(function()
            A.Record(-61, 100, 5)
            prices.image = { at = time(), owners = {}, items = { [-63] = "0,1,0,0," } }
            assert(A.NoneListed(-61), "missing from today's scan, not none listed")
            assert(select(2, A.Latest(-61)) == 100, "its prices not kept")
            prices.image.items[-61] = "0,1,50,0,"
            assert(not A.NoneListed(-61), "bids only in the scan taken as none listed")
            assert(not A.NoneListed(-64), "an item never seen taken as none listed")
            prices.image, prices.browsed, prices.browsedAll = nil, nil, nil
            A.BrowseHouse({ { itemKey = { itemID = -62 }, minPrice = 500, totalQuantity = 1 } })
            assert(#A.Bargains() == 0, "a browse alone gives one listing: no bargain")
        end)
        prices.items[-61], prices.image, prices.browsed, prices.browsedAll = nil, image, browsed, all
        if not ok then error(err, 0) end
    end },
    -- (a full scan keeps its image: every auction, no buyout too, sellers once each)
    { name = "auction scan image", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH, S = C_AuctionHouse, A.Settings()
        local rows = {
            { 1, 100, 120, "Bob", -5, 2 }, { 5, 400, 500, "Ann", -5, 3 }, { 1, 50, 0, "Bob", -5, 0 },
            { 2, 10, 30, nil, -4, 1 },
        }
        local saved = { AH.GetNumReplicateItems, AH.GetReplicateItemInfo, AH.GetReplicateItemTimeLeft, S.scan,
            ImprovedForeverAuctionDB.replicateAt }
        AH.GetNumReplicateItems = function() return #rows end
        AH.GetReplicateItemInfo = function(i)
            local r = rows[i + 1]
            return nil, nil, r[1], nil, nil, nil, nil, r[2], nil, r[3], nil, nil, nil, r[4], nil, nil, r[5]
        end
        AH.GetReplicateItemTimeLeft = function(i) return rows[i + 1][6] end
        S.scan, ImprovedForeverAuctionDB.replicateAt = true, 0
        local reader
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            for i = 1, 60 do
                local name = fn and debug.getupvalue(fn, i)
                if not name then break end
                if name == "FinishScan" then reader = fn end
            end
        end
        local ok, err = pcall(function()
            assert(reader, "the scan's reader not found")
            fire("REPLICATE_ITEM_LIST_UPDATE")
            reader()
            local image = A.Store().image
            assert(image and image.at and #image.owners == 2, "the sellers not kept once each")
            local bob = image.owners[1] == "Bob" and 1 or 2
            local ann = 3 - bob
            assert(image.items[-5] == bob .. ",1,100,120,2;" .. ann .. ",5,400,500,3;" .. bob .. ",1,50,0,0",
                "item -5: " .. tostring(image.items[-5]))
            assert(image.items[-4] == "0,2,10,30,1", "no seller given: " .. tostring(image.items[-4]))
            assert(image.lows[-5] == 100 and image.lows[-4] == 15, "the lowest of an item not kept")
        end)
        -- (sales from two scans an hour apart, item -3)
        local clock = time
        local function Scan(at, list)
            rows, ImprovedForeverAuctionDB.replicateAt = list, 0
            time = function() return at end
            fire("REPLICATE_ITEM_LIST_UPDATE")
            -- (an empty one is done at once)
            if #list > 0 then reader() end
        end
        local T = clock()
        local ok2, err2 = pcall(function()
            Scan(T, {
                { 1, 100, 100, "Bob", -3, 2 },   -- gone with 2 h at least left: bought
                { 5, 500, 500, "Ann", -3, 3 },   -- 2 of 5 left at its price: 3 bought
                { 1, 300, 300, "Cid", -3, 3 },   -- gone as Cid lists it cheaper: cancelled
                { 1, 100, 100, "Dan", -3, 0 },   -- gone in its last 30 min: may have run out
                { 1, 50, 0, "Eve", -3, 3 },      -- no buyout: cancelled
                { 1, 150, 150, "Fay", -3, 3 },   -- still up
                { 1, 190, 190, nil, -3, 3 },     -- still up, its seller given now
                { 20, 4000, 4000, "Hal", -3, 3 }, -- gone dearer than the cheapest still up: not bought
                { 1, 300, 300, "Ivy", -6, 3 },   -- gear (none stack): gone dearer, bought all the same
                { 1, 100, 100, "Jo", -6, 3 },
            })
            assert(A.Sold(-3) == nil or A.Sold(-3) == 0, "sales from one scan")
            Scan(T + 3600, {
                { 2, 200, 200, "Ann", -3, 3 }, { 1, 250, 250, "Cid", -3, 3 }, { 1, 150, 150, "Fay", -3, 3 },
                { 1, 190, 190, "Gus", -3, 3 }, { 1, 100, 100, "Jo", -6, 3 },
            })
            local units, hours = A.Sold(-3)
            assert(units == 4 and hours == 1, "sold " .. tostring(units) .. " in " .. tostring(hours) .. " h")
            assert(A.Sold(-6) == 1, "gear gone dearer: " .. tostring(A.Sold(-6)))
            assert(A.SaleText(-3) == nil, "a speed from 1 h watched")
            assert(A.SaleText(-3, nil, {}):find("collecting, 1.0 of 2 h", 1, true), "no word on a forecast still to come")
            Scan(T + 3600 + 9 * 3600, { { 1, 150, 150, "Fay", -3, 3 } })
            assert(A.Sold(-3) == 4, "scans 9 h apart compared")
            -- (4 sold in 2 h watched: 48 a day; then 24 h watched: 4 a day)
            Scan(T + 11 * 3600, { { 1, 150, 150, "Fay", -3, 3 } })
            local fast = A.SaleText(-3)
            assert(fast:find("≈ 48 sold a day", 1, true) and fast:find("watched 2 h", 1, true), "fast: " .. tostring(fast))
            local prices = A.Store()
            prices.watched = { [A.Today()] = 24 * 3600 }
            prices.items[-3] = { [A.Today()] = "80:20" }
            assert(A.SaleText(-3):find("≈ 4 sold a day · watched 24 h", 1, true), "slowly: " .. tostring(A.SaleText(-3)))
            -- (the time to a sale: 2 sold an hour, ahead = units listed at the price or under it, own ones too)
            local sold, sale = A.Sold, A.SaleText
            A.Sold = function() return 4, 2 end
            local at = { listings = { { unit = 100, count = 3 }, { unit = 120, count = 5 } }, price = 100 }
            assert(sale(-3, nil, at):find("one at the lowest price in ≈ 2 h", 1, true), "lowest: " .. sale(-3, nil, at))
            at.price, at.qty = 120, 2
            assert(sale(-3, nil, at):find("yours in ≈ 5 h at this price", 1, true), "yours: " .. sale(-3, nil, at))
            at.listings, at.price, at.qty = { { unit = 100, count = 8, own = 5 } }, 100, nil
            assert(sale(-3, nil, at):find("in ≈ 5 h", 1, true), "own counted: " .. sale(-3, nil, at))
            at.listings = { { unit = 100, count = 0 }, { unit = 200, count = 2 } }
            assert(sale(-3, nil, at):find("in ≈ 30 min", 1, true), "under an hour: " .. sale(-3, nil, at))
            -- (gear, no listing over one: its sales count every version, no time)
            at.listings = { { unit = 100, count = 1 }, { unit = 90, count = 1 } }
            local gear = sale(-3, nil, at)
            assert(gear:find("≈ 48 sold a day", 1, true) and not gear:find(" in ", 1, true), "gear: " .. gear)
            at.listings = { { unit = 100, count = 200 } }
            assert(sale(-3, nil, at):find("days", 1, true), "over 48 h: " .. sale(-3, nil, at))
            A.Sold = function() return 0, 6 end
            local none = sale(-3, nil, at)
            assert(none:find("none sold · watched 6 h", 1, true) and not none:find(" in ", 1, true), "none: " .. none)
            A.Sold = sold
            -- (the age of an auction over scans: kept from the first scan, none for a new one,
            -- a seller given or not given either time still the same, none after over 24 h)
            local T2 = T + 12 * 3600
            local function Aged(at)
                Scan(at, {
                    { 1, 100, 100, "Bob", -20, 3 }, { 1, 200, 200, "Ann", -20, 3 },
                    { 1, 100, 100, "Bob", -21, 3 }, { 1, 100, 100, nil, -22, 3 },
                })
            end
            Scan(T2, { { 1, 100, 100, "Bob", -20, 3 }, { 1, 100, 100, nil, -21, 3 }, { 1, 100, 100, "Bob", -22, 3 } })
            local items = A.Store().image.items
            assert(items[-20] == "1,1,100,100,3" and items[-21] == "0,1,100,100,3", "no age on a first scan: " .. items[-20])
            Aged(T2 + 600)
            items = A.Store().image.items
            assert(items[-20] == "1,1,100,100,3,10;2,1,200,200,3", "10 minutes up, the new one none: " .. items[-20])
            assert(items[-21] == "1,1,100,100,3,10", "its seller not given before: " .. items[-21])
            assert(items[-22] == "0,1,100,100,3,10", "its seller not given now: " .. items[-22])
            Aged(T2 + 1200)
            items = A.Store().image.items
            assert(items[-20] == "1,1,100,100,3,20;2,1,200,200,3,10", "20 minutes up, 10: " .. items[-20])
            Aged(T2 + 1200 + 25 * 3600)
            assert(A.Store().image.items[-20] == "1,1,100,100,3;2,1,200,200,3", "25 h later: no age")
            for id = -22, -20 do prices.items[id] = nil end
        end)
        time = clock
        AH.GetNumReplicateItems, AH.GetReplicateItemInfo, AH.GetReplicateItemTimeLeft, S.scan,
            ImprovedForeverAuctionDB.replicateAt = unpack(saved)
        local prices = A.Store()
        prices.image, prices.sold, prices.watched = nil, nil, nil
        prices.items[-5], prices.items[-4], prices.items[-3] = nil, nil, nil
        if not ok then error(err, 0) end
        if not ok2 then error(err2, 0) end
    end },
    -- (a price's time, and the line on the other houses)
    { name = "auction houses line", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local fresh, freshOld = A.PriceAge(time() - 18 * 60)
        assert(fresh == "18 min" and freshOld == false, "a fresh price's time: " .. tostring(fresh))
        local at = time() - 5400
        local old, isOld = A.PriceAge(at)
        assert(isOld and old:find(date("%d.%m. %H:%M", at), 1, true) and old:find("|cff9d917a", 1, true),
            "an old price's time: " .. tostring(old))
        assert(not A.PriceAge(at, true):find("|c", 1, true), "plain has a colour")
        local dayStart = (math.floor(time() / 86400) - 1) * 86400
        assert(A.PriceAge(dayStart, true) == date("%d.%m.", dayStart), "a day without its time shows a time: " .. A.PriceAge(dayStart, true))
        local today, house = A.Today(), A.house
        A.Store("N").items[-1] = { [today] = "150:5" }
        A.Store("H").items[-1] = { [today - 4] = "20000:3" }
        A.house = "H"
        local buying, selling = A.ElsewhereText(-1), A.ElsewhereText(-1, true)
        A.house = "A"
        local away = A.ElsewhereText(-1)
        A.house = house
        assert(buying and buying:find("|cff5fd35f(-99%)", 1, true) and not buying:find("H", 1, true),
            "buying elsewhere: " .. tostring(buying))
        assert(selling and selling:find("|cffff7a5c(-99%)", 1, true) and selling:find("27 |TInterface\\MoneyFrame\\UI-CopperIcon", 1, true),
            "selling elsewhere, after the cut: " .. tostring(selling))
        assert(away and away:find("H", 1, true) and away:find("N", 1, true) and not away:find("%", 1, true),
            "no prices here: " .. tostring(away))
        A.Store("N").items[-1], A.Store("H").items[-1] = nil, nil
    end },
    -- (a merchant's ware: its button has no bag, which the game errors on;
    -- the Wiki's page names every house's price)
    { name = "auction prices without a bag", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local A = IF and IF.Auction
        if not A then return end
        local getInfo, house = C_Container.GetContainerItemInfo, A.house
        local getOwner, addDouble = rawget(GameTooltip, "GetOwner"), rawget(GameTooltip, "AddDoubleLine")
        local lines = {}
        C_Container.GetContainerItemInfo = function(bag) if type(bag) ~= "number" then error("bad bag") end end
        GameTooltip.GetOwner = function() return { GetBagID = function() return nil end, GetID = function() return 3 end } end
        local rights = {}
        GameTooltip.AddDoubleLine = function(_, left, right) lines[#lines + 1] = left; rights[#rights + 1] = right end
        A.Store("H").items[999001] = { [A.Today()] = "150:5" }
        -- (yesterday's price: always more than an hour old)
        A.Store("A").items[999001] = { [A.Today() - 1] = "300:5" }
        A.Store("H").seenAt = A.Store("H").seenAt or {}
        A.Store("H").seenAt[999001] = time() - 60
        local oldAt = select(4, A.Latest(999001, "A"))
        A.Store("N").items[999001] = { [A.Today() - A.Settings().keepDays - 1] = "900:5" }
        A.house = "H"
        for _, fn in ipairs(tooltipPostCalls) do pcall(fn, GameTooltip, { id = 999001 }) end
        local first, firstRights = lines, rights
        -- (none listed here: the open house's own line says so, with its kept price)
        lines, rights = {}, {}
        A.Store("H").items[999001] = { [A.Today() - 1] = "150:5", [A.Today()] = "-" }
        for _, fn in ipairs(tooltipPostCalls) do pcall(fn, GameTooltip, { id = 999001 }) end
        assert(rights[1] == "" and lines[2]:find("Horde", 1, true) and rights[2]:find("|cff9d917anone listed · last|r ", 1, true),
            "none listed not on the open house's line: " .. tostring(rights[1]) .. "|" .. tostring(rights[2]))
        assert(not rights[2]:find(" min", 1, true), "yesterday's price with today's time: " .. tostring(rights[2]))
        -- (no kept price here, another house has one: a line of its own)
        A.Store("H").items[999001] = { [A.Today()] = "-" }
        lines, rights = {}, {}
        for _, fn in ipairs(tooltipPostCalls) do pcall(fn, GameTooltip, { id = 999001 }) end
        assert(rights[1] == "" and lines[2]:find("Horde", 1, true) and rights[2] == "|cff9d917anone listed|r"
            and lines[3]:find("Alliance", 1, true), "none listed without a kept price: " .. tostring(rights[2]))
        lines, rights = first, firstRights
        A.Store("H").items[999001] = { [A.Today()] = "150:5" }
        local page = IF.Wiki and IF.Wiki.Page("item", 999001)
        local notes = page and table.concat(page:notes(), " ")
        C_Container.GetContainerItemInfo, A.house = getInfo, house
        GameTooltip.GetOwner, GameTooltip.AddDoubleLine = getOwner, addDouble
        A.Store("H").items[999001], A.Store("A").items[999001], A.Store("N").items[999001] = nil, nil, nil
        A.Store("H").seenAt[999001] = nil
        assert(lines[1] == "Auction: lowest", "no price on a merchant's ware: " .. tostring(lines[1]))
        assert(lines[2]:find("Horde", 1, true) and lines[3]:find("Alliance", 1, true), "houses not open first: " .. tostring(lines[2]) .. tostring(lines[3]))
        assert(rights[2]:find(" min", 1, true), "fresh price without minutes: " .. tostring(rights[2]))
        -- (seen without its time: the day alone, no made-up time of day)
        assert(rights[3]:find("|cff9d917a" .. date("%d.%m.", oldAt) .. "|r", 1, true), "old price without its day alone: " .. tostring(rights[3]))
        if IF.Wiki then
            assert(page, "no Wiki page for the item")
            local h, a = notes:find("Horde house (", 1, true), notes:find("Alliance house (", 1, true)
            assert(h and a and h < a, "the Wiki's worth not each house's, the open one first: " .. notes)
            assert(notes:find("Its lowest price was", 1, true) and notes:find(" ago)", 1, true) and not notes:find("usually", 1, true),
                "the Wiki's lowest price text: " .. notes)
            assert(not notes:find("Neutral house", 1, true), "a house whose price is older than keepDays in the Wiki: " .. notes)
        end
    end },
    -- (the player's own auctions from the ledger: posted, sold, expired, cancelled, bought; S-306)
    { name = "auction own sales", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not (A and ImprovedForever.Ledger) then return end
        local IF = ImprovedForever
        local L = IF.Ledger
        local AH = C_AuctionHouse
        local wasTime, wasName, wasLedger, wasHouse, savedInfo = time, UnitName, IF.db.ledger, A.house, AH.GetItemKeyInfo
        IF.db.ledger = nil
        local ok, err = pcall(function()
            local DAY = 86400
            local b = os.time({ year = 2026, month = 6, day = 10, hour = 12 })
            local today = b + 119 * DAY
            local now, who = b, "Anna"
            -- (a local midnight two hours east of UTC: a compacted day sum reads back on its own day only with the noon shift)
            time = function(t) if t then return os.time(t) - 7200 end return now end
            UnitName = function() return who end
            A.house = "A"
            local function Book(at, name, ...) now, who = at, name; L.Book(...) end
            -- (old: compacted into day sums; item 5 only there)
            Book(b, "Anna", "ahsale", 1000, 2, 2, "A")
            Book(b, "Bob", "ahsale", 600, 2, 3, "A")
            Book(b, "Anna", "ahsale", 1000, 5, 2, "A")
            -- (the window of 7 days begins at (Today() - 6) days: the last instant before it is out)
            local from7 = (math.floor(today / DAY) - 6) * DAY
            Book(from7 - 1, "Anna", "ahsale", 100, 2, 1, "A")
            Book(from7, "Anna", "ahsale", 300, 2, 1, "A")
            Book(today - 7200, "Anna", "ahdeposit", -30, 2, 5, "A")
            Book(today - 7200, "Anna", "ahbuy", -30, 3, 1, "A")
            Book(today - 3600, "Anna", "ahbuy", -50, 3, 2, "A")
            Book(today - 3600, "Anna", "ahbuy", -77, 3, 1, "H")
            Book(today - 60, "Anna", "ahsale", 400, 2, 2, "A")
            Book(today - 60, "Anna", "ahcut", -20, 2, 2, "A")
            Book(today - 60, "Anna", "ahrefund", 10, 2, 2, "A")
            Book(today - 50, "Bob", "ahexpired", 0, 2, 1, "A")
            Book(today - 40, "Anna", "ahcancel", 0, 2, 1, "A")
            Book(today - 30, "Anna", "ahsale", 999, 2, 9, "H")
            -- (offline: a letter's sale with no owned list at all)
            Book(today - 20, "Anna", "ahsale", 90, 7, 3, "A")
            -- (a buy whose item the game did not say: in the sums and the day, in no item's row)
            Book(today - 10, "Anna", "ahbuy", -25, nil, nil, "A")
            now = today
            -- (one auction of item 2 still up: 4 units, a deposit of 12)
            L.Auctions()[1] = "1;A;2;4;100;12;" .. (today + 1000)
            L.Compact(b + 120 * DAY)
            assert(#IF.db.ledger.d == 3, "compaction moved " .. #IF.db.ledger.d)
            local CODES = { ahsale = true, ahexpired = true, ahcancel = true, ahbuy = true, ahdeposit = true, ahrefund = true }
            local sum = L.Sum(0, math.huge, { srcs = CODES, house = "A", item = 2 }, "src")
            local posted, sold, expired, cancelled, last = A.Own(2)
            assert(sold == sum.ahsale.qty and expired == sum.ahexpired.qty and cancelled == sum.ahcancel.qty
                and posted == sold + expired + cancelled + 4, "own: " .. table.concat({ tostring(posted), tostring(sold),
                tostring(expired), tostring(cancelled) }, " "))
            assert(sold == 9 and expired == 1 and cancelled == 1 and posted == 15, "own counts: " .. posted .. " " .. sold)
            assert(last == 200, "the last sale's unit price from the newest: " .. tostring(last))
            assert(select(5, A.Own(5)) == 500 and select(2, A.Own(5)) == 2, "last from a compacted day sum: " .. tostring(select(5, A.Own(5))))
            assert(A.Own(99) == nil, "an item never posted")
            assert(A.Own(7) == 3 and select(2, A.Own(7)) == 3 and select(3, A.Own(7)) == 0, "an offline sale counted as sold")
            -- (the other house's sale of 9 is no sale here)
            assert(select(2, A.Own(2)) == 9, "another house's sale counted")
            -- (sold per day: the old ones on their own calendar day, today's apart)
            local days = A.OwnSoldDays(2)
            local d0, dT = math.floor(b / DAY), math.floor(today / DAY)
            assert(days[d0] and days[d0][1] == 5 and days[d0][2] == 1600, "a compacted day sum on its own day")
            assert(days[dT] and days[dT][1] == 2 and days[dT][2] == 400, "today's sales")
            local other = A.OwnSoldDays(2, "H")
            assert(next(other) == dT and next(other, dT) == nil and other[dT][1] == 9, "another house's days")
            -- (My trades: all time and 7 days against the ledger's sums over the same codes)
            for _, span in ipairs({ 7, false }) do
                local items, total, byDay, spentByDay = A.Sales(span or nil)
                local from = span and from7 or 0
                local want = L.Sum(from, math.huge, { srcs = CODES, house = "A" }, "src")
                local function Of(src, key) return want[src] and want[src][key] or 0 end
                assert(total.sold == Of("ahsale", "qty") and total.copper == Of("ahsale", "amount")
                    and total.expired == Of("ahexpired", "qty") and total.cancelled == Of("ahcancel", "qty")
                    and total.bought == Of("ahbuy", "qty") and total.spent == -Of("ahbuy", "amount"),
                    "My trades against the ledger over " .. tostring(span) .. " days: " .. total.sold .. " sold, "
                    .. total.copper .. " copper, " .. total.bought .. " bought")
                assert(byDay[dT] == 490 and spentByDay[dT] == 105, "the day's copper: " .. tostring(byDay[dT]) .. " / "
                    .. tostring(spentByDay[dT]) .. " over " .. tostring(span))
                local two
                for _, e in ipairs(items) do if e.itemID == 2 then two = e end end
                -- (deposits paid 30, 10 back, 12 still up with its auction)
                assert(two and two.deposit == 8, "the deposits lost: " .. tostring(two and two.deposit))
            end
            local _, week = A.Sales(7)
            assert(week.sold == 1 + 2 + 3 and week.copper == 300 + 400 + 90, "the 7 days' window: " .. week.sold .. " sold")
            -- (the drawing of My trades on these bookings, one of 300 days ago too: all time in bars of 2 weeks)
            Book(today - 300 * DAY, "Anna", "ahsale", 50, 2, 2, "A")
            now = today
            local BY, SA = ImprovedForever.AuctionBuy, ImprovedForever.AuctionSales
            local render = BY.Render
            BY.Render = function() end
            local function Says(text)
                for _, f in ipairs(frames) do if f.__text == text then return true end end
            end
            local drawn, why = pcall(function()
                SA.Build(CreateFrame("Frame"), -60, CreateFrame("Button"))
                SA.Press("RIGHT") SA.Press("RIGHT") SA.Press("RIGHT")
                SA.Render()
                assert(Says("Earned / spent per 2 weeks") and Says("All time"), "all time not drawn in bars of 2 weeks")
                SA.Press("LEFT")
                SA.Render()
                assert(Says("Earned / spent per day"), "30 days not drawn by day")
                SA.Press("LEFT")
                -- (Y: All, Sold, Bought, All)
                SA.Press("Y")
                SA.Render()
                assert(Says("Earned per day") and Says("Not sold"), "the Sold filter not drawn")
                SA.Press("Y")
                SA.Render()
                assert(Says("Spent per day") and Says("Avg each") and not Says("vs usual"), "the Bought filter not drawn")
                SA.Press("Y")
                SA.Render()
                assert(Says("Net"), "All not back")
            end)
            BY.Render = render
            assert(drawn, "drawing: " .. tostring(why))
            -- (a commodity up asks a unit's: 3 at 30 are 90 as a whole)
            AH.GetItemKeyInfo = function(key) return key.itemID == 12 and { isCommodity = true } or nil end
            local function Goods(qty) return { auctionID = 9, itemKey = { itemID = 12 }, quantity = qty,
                timeLeftSeconds = 7200, buyoutAmount = 30 } end
            assert(A.OwnedUnit(Goods(3)) == 30 and A.OwnedTotal(Goods(3)) == 90, "a commodity up's unit or whole")
            assert(A.OwnedTotal({ itemKey = { itemID = 13 }, quantity = 3, buyoutAmount = 30 }) == nil,
                "a whole told before its item's info is in")
            -- (the login clean-up: a fresh realm table with the old counters loses them, the rest stays)
            local db = ImprovedForeverAuctionDB
            for name in pairs(db.realms) do
                db.realms[name] = { houses = { A = { items = { [1] = { [5] = "a" }, }, own = { [2] = "1:1:0:0:0" },
                    mine = { [1] = "2:1:5:0:1" }, mineSold = {}, mineBought = {}, mineLost = {}, deposits = {} } } }
            end
            local house = A.Store("A")
            assert(house.items and house.items[1][5] == "a", "the prices lost in the clean-up")
            for _, key in ipairs({ "own", "mine", "mineSold", "mineBought", "mineLost", "deposits" }) do
                assert(house[key] == nil, "the old counter " .. key .. " not dropped at login")
            end
        end)
        time, UnitName, IF.db.ledger, A.house, AH.GetItemKeyInfo = wasTime, wasName, wasLedger, wasHouse, savedInfo
        if not ok then error(err, 0) end
    end },
    -- (a search by a gear's browse key keeps its prices, without an auction bought this visit)
    { name = "auction gear search kept", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH, CI = C_AuctionHouse, C_Item
        local saved = { AH.HasFullItemSearchResults, AH.GetNumItemSearchResults, AH.GetItemSearchResultInfo,
            AH.IsThrottledMessageSystemReady, CI.GetItemInfo, CI.IsEquippableItem }
        local key = { itemID = -9, itemLevel = 0, itemSuffix = 0 }
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.HasFullItemSearchResults = function() return true end
        AH.GetNumItemSearchResults = function() return 2 end
        AH.GetItemSearchResultInfo = function(_, i)
            return { buyoutAmount = i == 1 and 50 or 80, quantity = 1, auctionID = 100 + i, itemKey = key }
        end
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, 100 end
        CI.IsEquippableItem = function() return true end
        A.Store().image = { at = 1, owners = {}, items = {} }
        A.MarkBought(101)
        local got
        A.Search(-9, false, nil, function(l) got = l end, key)
        fire("ITEM_SEARCH_RESULTS_UPDATED", key)
        local below = A.BelowVendor()
        AH.HasFullItemSearchResults, AH.GetNumItemSearchResults, AH.GetItemSearchResultInfo,
            AH.IsThrottledMessageSystemReady, CI.GetItemInfo, CI.IsEquippableItem = unpack(saved)
        fire("AUCTION_HOUSE_CLOSED")
        A.Store().image, A.Store().items[-9] = nil, nil
        assert(type(got) == "table" and #got == 1 and got[1].unit == 80, "a bought auction offered again")
        assert(#below == 1 and below[1].minPrice == 80, "the gear search's prices not kept, or a bought one in them")
    end },
    -- (searches: one of the same item joins, another's ends it unanswered; bids
    -- only are not "none listed"; every view reads the last listings; the
    -- Buy list's lowest kept)
    { name = "auction search shared", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH = C_AuctionHouse
        local saved = { AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults,
            AH.GetCommoditySearchResultInfo, AH.IsThrottledMessageSystemReady }
        local rows = { { unitPrice = 50, quantity = 3, auctionID = 1 }, { unitPrice = 0, quantity = 1, auctionID = 2 } }
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.HasFullCommoditySearchResults = function() return true end
        AH.GetNumCommoditySearchResults = function() return #rows end
        AH.GetCommoditySearchResultInfo = function(_, i) return rows[i] end
        local ok, err = pcall(function()
            local a, b, c = false, false, false
            A.Search(-8, true, nil, function(l) a = l end)
            A.Search(-8, true, nil, function(l) b = l end)
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", -8)
            assert(type(a) == "table" and b == a and #a == 1 and a.bidOnly == 1, "a joined search not answered")
            assert(A.Listed(-8)[1].unit == 50, "the listings not kept for the other views")
            local offers = A.OffersText(A.Listed(-8))
            assert(offers:find("1 offer, 3 up", 1, true) and offers:find("1 with bids only", 1, true), offers)
            rows = { { unitPrice = 0, quantity = 1, auctionID = 2 } }
            A.Search(-8, true, nil, function() end)
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", -8)
            assert(not A.NoneListed(-8), "bids only taken as none listed")
            A.Search(-6, true, nil, function(l) c = l end)
            A.Search(-5, true, nil, function() end)
            assert(c == nil, "a replaced search left hanging")
            -- (gear: a result per version, the cheapest its lowest)
            A.RecordBrowse({ { itemKey = { itemID = -4 }, minPrice = 70, totalQuantity = 2 },
                { itemKey = { itemID = -4, itemLevel = 5 }, minPrice = 90, totalQuantity = 1 } })
            assert(select(2, A.Latest(-4)) == 70, "the Buy list's lowest not kept: " .. tostring(select(2, A.Latest(-4))))
        end)
        AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults, AH.GetCommoditySearchResultInfo,
            AH.IsThrottledMessageSystemReady = unpack(saved)
        fire("AUCTION_HOUSE_CLOSED")
        for id = -8, -4 do A.Store().items[id] = nil end
        if not ok then error(err, 0) end
    end },
    -- (our lists, which the server doesn't filter: "Up to my level", the qualities and "Usable only" here)
    { name = "auction our lists filtered", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and IF.Upgrades) then return end
        local cats, main, info, usable = rawget(_G, "AuctionCategories"), BY.main, C_Item.GetItemInfo, IF.Upgrades.Usable
        local s = A.Settings()
        local saved = { s.buyUsable, s.buyMyLevel, s.buyQualities }
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        BY.main, BY.search = 2, ""
        -- (-51: level 70, -52: level 1 and poor, -53: level 1, can't be used)
        C_Item.GetItemInfo = function(id)
            return "x", nil, id == -52 and 0 or 2, nil, id == -51 and 70 or 1
        end
        IF.Upgrades.Usable = function(link) return link ~= "item:-53" end
        local ok, err = pcall(function()
            BY.allResults = { { itemKey = { itemID = -51 } }, { itemKey = { itemID = -52 } }, { itemKey = { itemID = -53 } } }
            s.buyUsable, s.buyMyLevel, s.buyQualities = false, true, {}
            BY.FilterResults()
            assert(#BY.results == 2, "a level 70 item kept up to my level: " .. #BY.results)
            s.buyMyLevel, s.buyQualities = false, { [2] = true }
            BY.FilterResults()
            assert(#BY.results == 2 and BY.results[1].itemKey.itemID == -51, "a poor item kept, uncommon ticked")
            s.buyUsable, s.buyQualities = true, {}
            BY.FilterResults()
            assert(#BY.results == 2, "an unusable item kept with usable only: " .. #BY.results)
        end)
        rawset(_G, "AuctionCategories", cats)
        BY.main, C_Item.GetItemInfo, IF.Upgrades.Usable = main, info, usable
        s.buyUsable, s.buyMyLevel, s.buyQualities = saved[1], saved[2], saved[3]
        BY.allResults, BY.results = {}, {}
        if not ok then error(err, 0) end
    end },
    -- (a name search: the filters that hide what the server sent are counted in the
    -- line and said by the empty list; a category's line counts as before)
    { name = "auction search filters counted", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and A and BY.window) then return end
        local s, AH = A.Settings(), C_AuctionHouse
        local cats, main, search, shown = rawget(_G, "AuctionCategories"), BY.main, BY.search, BY.window:IsShown()
        local info, full = C_Item.GetItemInfo, AH.HasFullBrowseResults
        local saved = { s.buyUsable, s.buyMyLevel, s.buyAffordable, s.buyUpgrades, s.buyQualities }
        -- (-61 and -62: level 70, -63: level 1)
        local levels = { [-61] = 70, [-62] = 70 }
        C_Item.GetItemInfo = function(id) return "x", nil, 2, nil, levels[id] or 1 end
        local function Item(id) return { itemKey = { itemID = id }, minPrice = 100, totalQuantity = 1 } end
        -- (the line over the list: the one with the middle dot between its parts)
        local function Status()
            local text = ""
            for _, f in ipairs(frames) do
                if type(f.__text) == "string" and f.__text:find("   \194\183   ", 1, true) then text = f.__text end
            end
            return text
        end
        local function Ends(want)
            local text = Status()
            assert(text:sub(-#want) == want, "the line ends: " .. text .. ", not: " .. want)
        end
        local function Says(text)
            for _, f in ipairs(frames) do
                if f.__text == text and f:IsVisible() then return true end
            end
        end
        local function Render(list)
            BY.allResults = list
            BY.FilterResults()
            BY.searching = false
            BY.Render()
        end
        local ok, err = pcall(function()
            BY.window:Show()
            AH.HasFullBrowseResults = function() return true end
            s.buyUsable, s.buyAffordable, s.buyUpgrades, s.buyQualities = false, false, "mark", {}
            BY.search = "wild"
            s.buyMyLevel = true
            Render({ Item(-61), Item(-62) })
            Ends("0 of 2 shown (filters)")
            assert(Says("Hidden by your filters"), "all hidden not said by the empty list")
            Render({ Item(-61), Item(-63) })
            Ends("1 of 2 shown (filters)")
            s.buyMyLevel = false
            Render({ Item(-61), Item(-63) })
            Ends("2 found")
            s.buyMyLevel = true
            Render({})
            Ends("0 found")
            assert(Says("Nothing listed here"), "an empty offer not said so")
            AH.HasFullBrowseResults = function() return false end
            Render({ Item(-61), Item(-63) })
            Ends("1 of 2+ shown (filters)")
            AH.HasFullBrowseResults = function() return true end
            BY.search = string.rep("\195\164", 60)
            Render({ Item(-61), Item(-63) })
            Ends("1 of 2 shown (filters)")
            local text = Status()
            assert(text:find(string.rep("\195\164", 40) .. "...", 1, true) and not text:find(string.rep("\195\164", 41), 1, true),
                "the search text not cut at whole characters: " .. text)
            BY.search = ""
            rawset(_G, "AuctionCategories", { { name = "Weapons" } })
            -- (main 1 is the category; 2 on is our lists, which show their own lines)
            BY.main = 1
            Render({ Item(-61), Item(-63) })
            Ends("2 found")
        end)
        AH.HasFullBrowseResults = full
        C_Item.GetItemInfo = info
        rawset(_G, "AuctionCategories", cats)
        BY.main, BY.search, BY.allResults, BY.results, BY.searching = main, search, {}, {}, false
        s.buyUsable, s.buyMyLevel, s.buyAffordable, s.buyUpgrades, s.buyQualities = unpack(saved, 1, 5)
        BY.window:SetShown(shown)
        if not ok then error(err, 0) end
    end },
    -- (a name search whose items' levels come after the first part: the filters hide
    -- what was kept, so the next part is asked for)
    { name = "auction search asks on when item data hides", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and A and BY.window) then return end
        local s, AH = A.Settings(), C_AuctionHouse
        local info, full, request, after = C_Item.GetItemInfo, AH.HasFullBrowseResults, AH.RequestMoreBrowseResults, C_Timer.After
        local shown, search = BY.window:IsShown(), BY.search
        local saved = { s.buyUsable, s.buyMyLevel, s.buyAffordable, s.buyUpgrades, s.buyQualities }
        local timers, asked, level = {}, 0, nil
        C_Item.GetItemInfo = function(id) return "x", nil, 2, nil, level end
        AH.HasFullBrowseResults = function() return false end
        AH.RequestMoreBrowseResults = function() asked = asked + 1 end
        C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
        local ok, err = pcall(function()
            BY.window:Show()
            s.buyUsable, s.buyAffordable, s.buyUpgrades, s.buyQualities = false, false, "mark", {}
            s.buyMyLevel = true
            BY.search = "wild"
            BY.allResults = { { itemKey = { itemID = -61 }, minPrice = 100, totalQuantity = 1 },
                { itemKey = { itemID = -62 }, minPrice = 100, totalQuantity = 1 } }
            -- (the first part: the levels not known yet, so both kept, nothing more asked)
            BY.FilterResults()
            BY.searching = false
            assert(#BY.results == 2 and asked == 0, "the first part not kept as it came")
            level = UnitLevel("player") + 10
            fire("GET_ITEM_INFO_RECEIVED")
            for _, fn in ipairs(timers) do fn() end
            assert(#BY.results == 0, "the levels did not hide the items: " .. #BY.results)
            assert(asked == 1, "the next part not asked for once the items hid the list: " .. asked)
        end)
        C_Item.GetItemInfo, AH.HasFullBrowseResults, AH.RequestMoreBrowseResults, C_Timer.After =
            info, full, request, after
        BY.search, BY.allResults, BY.results, BY.searching = search, {}, {}, false
        s.buyUsable, s.buyMyLevel, s.buyAffordable, s.buyUpgrades, s.buyQualities = unpack(saved, 1, 5)
        BY.window:SetShown(shown)
        if not ok then error(err, 0) end
    end },
    -- (a name search asks the server for every quality and level, whatever is ticked)
    { name = "auction search sent without its filters", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and A and BY.window) then return end
        local s, AH = A.Settings(), C_AuctionHouse
        local send, ready, after = AH.SendBrowseQuery, AH.IsThrottledMessageSystemReady, C_Timer.After
        local open, focused, tab = A.IsOpen, A.focused, BY.tab
        local shown, search = BY.window:IsShown(), BY.search
        local saved = { s.buyUsable, s.buyMyLevel, s.buyQualities }
        local timers, query = {}, nil
        AH.SendBrowseQuery = function(q) query = q end
        AH.IsThrottledMessageSystemReady = function() return true end
        C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
        A.IsOpen, A.focused = function() return true end, function() return nil end
        local ok, err = pcall(function()
            BY.window:Show()
            BY.tab, BY.search = "buy", "wild"
            s.buyUsable, s.buyMyLevel, s.buyQualities = true, true, { [3] = true }
            BY.Query()
            for _, fn in ipairs(timers) do fn() end
            assert(query, "the search was not sent")
            assert(#query.filters == 6, "not the six qualities alone: " .. #query.filters)
            assert(query.maxLevel == 0, "a level sent: " .. tostring(query.maxLevel))
        end)
        AH.SendBrowseQuery, AH.IsThrottledMessageSystemReady, C_Timer.After = send, ready, after
        A.IsOpen, A.focused, BY.tab = open, focused, tab
        BY.search, BY.allResults, BY.results, BY.searching = search, {}, {}, false
        s.buyUsable, s.buyMyLevel, s.buyQualities = unpack(saved, 1, 3)
        BY.window:SetShown(shown)
        if not ok then error(err, 0) end
    end },
    -- (our lists come without the server: while it is busy, after a visit closed while searching, and row by row)
    { name = "auction our lists never wait", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and BY.window) then return end
        local AH, CI = C_AuctionHouse, C_Item
        local saved = { AH.IsThrottledMessageSystemReady, AH.MakeItemKey, CI.GetItemInfo, C_Timer.After, A.IsOpen, A.focused,
            A.ScanWait, GetTime, debugprofilestop }
        local cats, main, sub, search, tab = rawget(_G, "AuctionCategories"), BY.main, BY.sub, BY.search, BY.tab
        local shown, timers, now, clock, sell = BY.window:IsShown(), {}, 5000, 0, 100
        local work
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            for i = 1, fn and 9 or 0 do
                local n, v = debug.getupvalue(fn, i)
                if n == "toldAt" then work = f end
                if type(v) == "function" and debug.getinfo(v).source:find("Auction.lua", 1, true) then
                    for j = 1, 9 do if debug.getupvalue(v, j) == "toldAt" then work = f end end
                end
            end
        end
        assert(work, "no frame making the deals")
        AH.IsThrottledMessageSystemReady = function() return false end
        AH.MakeItemKey = function(id) return { itemID = id } end
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, sell end
        C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
        A.IsOpen, A.focused, A.ScanWait = function() return true end, function() return nil end, function() return 900 end
        GetTime = function() return now end
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        local function Timers() local list = timers timers = {} for _, fn in ipairs(list) do fn() end end
        local function Open(image)
            fire("AUCTION_HOUSE_CLOSED")
            A.Store().image = image
            BY.searching = true             -- (as a visit closed while searching leaves it)
            fire("AUCTION_HOUSE_SHOW")
            BY.main, BY.sub, BY.search, BY.tab = 3, 1, "", "buy"
            BY.window:Show()
            assert(not BY.searching, "still searching from the visit before")
            BY.Query()
            Timers()
        end
        local items = { [-3] = "0,1,0,50,3", [-4] = "0,1,0,60,3", [-5] = "0,1,0,70,3" }
        local ok, err = pcall(function()
            Open({ at = 1, owners = {}, items = items })
            local all = #BY.allResults      -- (other checks' items too)
            assert(not BY.searching and all >= 3, "the list waits for the busy server: " .. all)
            -- (a slice makes one item)
            debugprofilestop = function() clock = clock + 10 return clock end
            Open({ at = 2, owners = {}, items = items })
            local n = #BY.allResults
            assert(BY.filling and n < all, "made at once: " .. n)
            local grew
            for _ = 1, 99 do
                now = now + 1
                if work:IsShown() then work.__scripts.OnUpdate(work, 1) end
                grew = grew or BY.filling and not BY.searching and #BY.allResults > 0
            end
            assert(grew, "the rows made not shown meanwhile")
            assert(not BY.filling and #BY.allResults == all, "the rest not shown: " .. #BY.allResults)
            -- (the vendor prices come in later)
            debugprofilestop, sell = saved[9], nil
            Open({ at = 3, owners = {}, items = items })
            assert(#BY.allResults == 0, "a deal without a vendor price")
            sell = 100
            for id in pairs(items) do fire("GET_ITEM_INFO_RECEIVED", id, true) end
            Timers()
            assert(work:IsShown(), "the items priced later wait for the next visit")
            work.__scripts.OnUpdate(work, 1)
            assert(#BY.allResults >= 3, "the items priced later not shown: " .. #BY.allResults)
        end)
        fire("AUCTION_HOUSE_CLOSED")
        debugprofilestop = saved[9]
        AH.IsThrottledMessageSystemReady, AH.MakeItemKey, CI.GetItemInfo, C_Timer.After, A.IsOpen, A.focused, A.ScanWait, GetTime =
            unpack(saved, 1, 8)
        rawset(_G, "AuctionCategories", cats)
        BY.main, BY.sub, BY.search, BY.tab = main, sub, search, tab
        BY.searching, BY.filling, BY.queryWaiting, BY.allResults, BY.results = false, false, false, {}, {}
        A.Store().image = nil
        BY.window:SetShown(shown)
        if not ok then error(err, 0) end
    end },
    -- (the house's browse under way: our list's rows kept where they are, the gone
    -- ones out, new ones at the end; in their order once it is through)
    { name = "auction list still while browsing", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, A = IF and IF.AuctionBuy, IF and IF.Auction
        if not (BY and BY.RemakeOurs) then return end
        local cats, main, sub, getInfo = rawget(_G, "AuctionCategories"), BY.main, BY.sub, C_Item.GetItemInfo
        local makeKey = C_AuctionHouse.MakeItemKey
        C_AuctionHouse.MakeItemKey = function(id) return { itemID = id } end
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        BY.main, BY.sub, BY.search = 3, 1, ""
        C_Item.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, 100 end
        local ok, err = pcall(function()
            A.Store().image = { at = 1, owners = {}, items = { [-3] = "0,1,0,50,3", [-4] = "0,1,0,60,3" } }
            local function Ids()
                local ids = {}
                for _, r in ipairs(BY.allResults) do
                    local id = r.itemKey.itemID
                    if id == -3 or id == -4 or id == -77 then ids[#ids + 1] = id end
                end
                return table.concat(ids, " ")
            end
            BY.allResults = { { itemKey = { itemID = -77 } }, { itemKey = { itemID = -3 } } }
            BY.results, BY.sweeping = {}, true
            BY.RemakeOurs(true)
            assert(Ids() == "-3 -4", "rows moved while browsing: " .. Ids())
            assert(BY.allResults[1].under, "a row kept as it was made before")
            BY.sweeping = false
            BY.RemakeOurs(true)
            -- (-3 gains the most)
            BY.allResults = { BY.allResults[2], BY.allResults[1] }
            BY.RemakeOurs(true)
            assert(Ids() == "-3 -4", "not in their order once browsed: " .. Ids())
        end)
        rawset(_G, "AuctionCategories", cats)
        BY.main, BY.sub, BY.sweeping, C_Item.GetItemInfo = main, sub, false, getInfo
        C_AuctionHouse.MakeItemKey = makeKey
        wipe(BY.toCheck)
        A.Store().image, A.Store().items[-3], A.Store().items[-4] = nil, nil, nil
        BY.allResults, BY.results = {}, {}
        if not ok then error(err, 0) end
    end },
    -- (a search waiting or unanswered: no background message goes, A.Quiet)
    { name = "auction quiet behind a search", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH = C_AuctionHouse
        local saved = { AH.IsThrottledMessageSystemReady, AH.SendSearchQuery, A.IsOpen }
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.SendSearchQuery = function() end
        A.IsOpen = function() return true end
        local ok, err = pcall(function()
            assert(A.Quiet(), "nothing under way, not quiet")
            A.Search(-30, true, nil, function() end)
            assert(not A.Quiet(), "a search unanswered, the background let go")
        end)
        fire("AUCTION_HOUSE_CLOSED")
        AH.IsThrottledMessageSystemReady, AH.SendSearchQuery, A.IsOpen = unpack(saved)
        if not ok then error(err, 0) end
    end },
    -- (an item's screen in front: only its own refresh goes; the rest waits for the focus to move on)
    { name = "auction item in front has the house", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DT, BY, A = IF and IF.AuctionDetail, IF and IF.AuctionBuy, IF and IF.Auction
        if not (DT and BY and A) then return end
        local AH = C_AuctionHouse
        local key, other = { itemID = -21, itemLevel = 0, itemSuffix = 0 }, { itemID = -22, itemLevel = 0, itemSuffix = 0 }
        local names = { "IsThrottledMessageSystemReady", "GetItemKeyInfo", "HasFullItemSearchResults",
            "GetNumItemSearchResults", "GetItemSearchResultInfo", "SendSearchQuery", "SendSellSearchQuery",
            "SendBrowseQuery", "RequestMoreBrowseResults", "QueryOwnedAuctions" }
        local saved, sent = {}, {}
        for _, n in ipairs(names) do saved[n] = AH[n] end
        for _, n in ipairs({ "SendSearchQuery", "SendSellSearchQuery", "SendBrowseQuery", "RequestMoreBrowseResults",
            "QueryOwnedAuctions" }) do
            AH[n] = function() sent[#sent + 1] = n end
        end
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.GetItemKeyInfo = function() return { isCommodity = false, isEquipment = true, itemName = "Test", quality = 1 } end
        AH.HasFullItemSearchResults = function() return true end
        AH.GetNumItemSearchResults = function() return 1 end
        AH.GetItemSearchResultInfo = function()
            return { buyoutAmount = 50, quantity = 1, auctionID = 321, itemKey = key }
        end
        local poller
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            for i = 1, 20 do
                if fn and debug.getupvalue(fn, i) == "WatchTick" then poller = fn end
            end
        end
        assert(poller, "the live refresh's poller not found")
        -- (the screen's frame, which the stand-in leaves outside the Buy page: SetParent does nothing)
        local detail
        for i = 1, 40 do
            local n, v = debug.getupvalue(DT.Home, i)
            if n == "detail" then detail = v end
        end
        assert(detail, "the item screen's frame not found")
        local detailParent = detail.__parent
        detail.__parent = BY.buyPage
        local getTime0, isOpen, cats, shown = GetTime, A.IsOpen, rawget(_G, "AuctionCategories"), BY.window.__shown
        local openResult = DT.OpenResult
        local keep = { BY.main, BY.search, BY.tab, BY.swept, BY.IsShown }
        local padWas = IF.Input.Pad
        local now = 1000
        GetTime = function() return now end
        A.IsOpen = function() return true end
        BY.window:Show()
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        BY.main, BY.search, BY.tab, BY.swept = 1, "", "buy", true
        local function window() BY.window:GetScript("OnUpdate")(BY.window, 0.1) end
        local function clear(want, what)
            assert(table.concat(sent, " ") == want, what .. ": " .. table.concat(sent, " "))
            sent = {}
        end
        -- (a search of the poller's timed out: nothing pending)
        local function settle()
            now = now + 10
            poller()
        end
        local ok, err = pcall(function()
            DT.OpenResult({ itemKey = key })
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            local D = DT.Get()
            assert(D and #D.listings == 1, "the item's listings not in")
            -- (its opening keeps the house a moment: past it)
            now = now + 10
            sent = {}
            BY.detailFocus = true
            assert(A.focused(), "an open item has no focus")
            assert(not A.Quiet() and A.Quiet(true), "the focus does not hold the background only")
            BY.toCheck, BY.sweeping, BY.sweepMore, BY.queryWaiting = { { itemKey = other } }, true, true, true
            assert(not D.watch.paused(), "the list's waits stop the focused item's refresh")
            window()
            poller()
            clear("SendSearchQuery", "with the focus: only the item's refresh")
            assert(BY.toCheck[1] and BY.sweepMore and BY.queryWaiting, "the focus let a waiting one go")
            settle()
            sent = {}
            BY.toCheck = {}
            window()
            clear("", "the house's browse with the focus")
            -- (a category up: its list waits for the focus too)
            BY.main, BY.sub, BY.subsub = 1, 1, 1
            BY.queryWaiting = true
            window()
            assert(BY.queryWaiting, "a category's browse sent with the focus")
            clear("", "a category's browse with the focus")
            -- (one of our lists up: its row in front keeps the house free for a
            -- press a second after its answer, then the house's browse has its turn, then
            -- the row again; the last part in, the browse begins anew; R2 held: none)
            DT.Close(true)
            BY.main, BY.swept, BY.sweeping, BY.sweepMore, BY.queryWaiting = 2, true, false, false, false
            BY.searching, BY.backAt = false, 0
            IF.Input.Pad = function() return true end
            local deal = { limit = function() return 100 end, most = function() end, none = "none" }
            local row = { { itemKey = key, minPrice = 50, totalQuantity = 1, under = { { 50, 1 } }, sell = 100 } }
            BY.results, BY.index = row, 1
            DT.OpenDeal({ itemKey = key }, deal)
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            sent = {}
            assert(DT.Get().deal and not A.focused(), "an item in a deal list has the house to itself")
            local function frame(by)
                now = now + by
                BY.results = row
                window()
                poller()
            end
            frame(0.5)
            clear("", "the hold after a row's answer")
            BY.armed = true
            frame(0.6)
            clear("", "the background with R2 held")
            BY.armed = false
            frame(0)
            clear("SendBrowseQuery", "the house's browse after the hold")
            frame(0.1)
            clear("", "the row's refresh with the browse unanswered")
            C_AuctionHouse.HasFullBrowseResults = function() return false end
            C_AuctionHouse.GetBrowseResults = function() return {} end
            fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            sent = {}
            BY.results = row
            poller()
            clear("SendSearchQuery", "the row's turn after a part of the browse")
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            frame(0.5)
            clear("", "the hold after the same auctions again")
            frame(0.6)
            clear("RequestMoreBrowseResults", "the browse's next part")
            C_AuctionHouse.HasFullBrowseResults = function() return true end
            fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            DT.Close(true)
            settle()
            BY.results, BY.index = {}, 1
            sent = {}
            window()
            clear("SendBrowseQuery", "the browse from the start again")
            window()
            clear("", "a second browse beside the first")
            now = now + 6
            window()
            clear("SendBrowseQuery", "a browse never answered begun anew")
            BY.main, BY.sweeping, BY.sweepMore = 1, false, false
            C_AuctionHouse.HasFullBrowseResults, C_AuctionHouse.GetBrowseResults = nil, nil
            DT.OpenResult({ itemKey = key })
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            BY.detailFocus = true
            -- (no focus: each goes, one at a time)
            BY.detailFocus = false
            settle()
            settle()
            sent = {}
            assert(not A.focused(), "the focus stays")
            assert(A.Quiet(), "not quiet: a search pending")
            BY.main, BY.toCheck, BY.sweeping, BY.sweepMore, BY.queryWaiting = 2, { { itemKey = other } }, false, false, false
            window()
            clear("SendSearchQuery", "an offer check without the focus")
            settle()
            BY.sweepMore = true
            window()
            clear("RequestMoreBrowseResults", "the house's browse without the focus")
            BY.queryWaiting = true
            window()
            assert(not BY.queryWaiting, "the list's search held without the focus")
            sent = {}
            -- (a category's own browse: held on another tab, and by a new list asked for till that settles)
            local ours = BY.main
            for i = 1, 10 do
                BY.main = i
                BY.queryWaiting, BY.tab = true, "sell"
                window()
                assert(BY.queryWaiting and #sent == 0, "the Buy list searched on the Sell tab")
                BY.tab = "buy"
                window()
                if sent[1] then break end
            end
            clear("SendBrowseQuery", "a category's browse once back on Buy")
            BY.queryWaiting = true
            BY.Query()
            window()
            clear("", "a new list's search before it settled")
            BY.main, BY.searching = ours, false
            -- (a search pending, no item open: no preload; the list's own preview opens nothing here)
            DT.Close(true)
            DT.OpenResult = function() end
            BY.main = 1
            BY.results, BY.index, BY.searching, BY.restingOn =
                { { itemKey = other, minPrice = 50, totalQuantity = 1 } }, 1, false, nil
            A.Search(-23, true, nil, function() end)
            sent = {}
            window()
            now = now + 1
            window()
            clear("", "a preload behind a pending search")
            settle()
            now = now + 1
            window()
            clear("SendSearchQuery", "a preload when quiet")
        end)
        GetTime, A.IsOpen, DT.OpenResult, IF.Input.Pad = getTime0, isOpen, openResult, padWas
        A.Store().browsed, A.Store().browsedAll = nil, nil
        detail.__parent = detailParent
        BY.window.__shown = shown
        rawset(_G, "AuctionCategories", cats)
        BY.main, BY.search, BY.tab, BY.swept, BY.IsShown = unpack(keep)
        BY.toCheck, BY.results, BY.restingOn = {}, {}, nil
        BY.sweeping, BY.sweepMore, BY.queryWaiting, BY.detailFocus = false, false, false, false
        DT.Close(true)
        for _, n in ipairs(names) do AH[n] = saved[n] end
        fire("AUCTION_HOUSE_CLOSED")
        if not ok then error(err, 0) end
    end },
    -- (the server takes 100 searches a minute: 10 kept for the player, a buy never counted)
    -- (the watchlist's prices: the stackable goods in one request (100 at most, the rest in turn),
    -- gear apart; a hit searched at once once its price changed, else each 10 s; the sound after
    -- that search only; the Buy list and the house prices left alone)
    { name = "auction watchlist prices in one request", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local WL = IF and IF.AuctionWatchlist
        if not WL then return end
        local AH = C_AuctionHouse
        local rig = AuctionRig(true)
        local BY, A = rig.BY, rig.A
        local db = rawget(_G, "ImprovedForeverAuctionDB")
        local kept, copper, info = db and db.watchlist, AH.SupportsCopperValues, AH.GetItemKeyInfo
        local makeKey, quiet, searchItem = AH.MakeItemKey, A.Quiet, A.Search
        local watchSound, results = A.Settings().watchSound, BY.results
        local play, plays = rawget(_G, "PlaySound"), 0
        AH.MakeItemKey = function(id) return { itemID = id, itemLevel = 0, itemSuffix = 0 } end
        AH.SupportsCopperValues = function() return true end
        AH.GetItemKeyInfo = function(key) return { isCommodity = key.itemID ~= -2, itemName = "Test", quality = 1 } end
        ImprovedForeverAuctionDB = db or {}
        local list = {}
        ImprovedForeverAuctionDB.watchlist = list
        local ok, err = pcall(function()
            local page
            for _, t in ipairs(BY.TABS) do
                if t.key == "watch" then page = t end
            end
            assert(page == WL, "no Watchlist tab")
            if not page.frame then page.frame = page.Build(CreateFrame("Frame")) end
            BY.tab = "watch"
            page.Show()
            -- (a frame of time: the answer to the request sent in it, the house's browse)
            local function tick(by, browse)
                rig.now = rig.now + by
                local sent = #rig.bulks
                page.Update(rig.now)
                rig.browse = browse or {}
                -- (the house answers only the request sent in this frame)
                if #rig.bulks > sent then fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end
            end
            local asked = {}
            A.Search = function(id) asked[#asked + 1] = id end
            -- (101 goods: 100, then the 101st, then 100 again)
            for i = 1, 101 do list[i] = { id = -1000 - i, on = true } end
            tick(6)
            tick(6)
            tick(6)
            assert(#rig.bulks == 3, "requests: " .. #rig.bulks)
            assert(#rig.bulks[1] == 100 and #rig.bulks[2] == 1 and #rig.bulks[3] == 100,
                "sizes: " .. #rig.bulks[1] .. " " .. #rig.bulks[2] .. " " .. #rig.bulks[3])
            assert(rig.bulks[2][1].itemID == -1101, "the second request not the 101st good")
            assert(#asked == 0, "searched without a hit: " .. table.concat(asked, " "))
            -- (gear: searched alone, kept out of the request)
            list = {}
            ImprovedForeverAuctionDB.watchlist = list
            list[1], list[2] = { id = -41, on = true, max = 100 }, { id = -2, on = true, max = 100 }
            rig.bulks, asked = {}, {}
            tick(6)
            tick(6)
            assert(#rig.bulks == 1 and #rig.bulks[1] == 1 and rig.bulks[1][1].itemID == -41, "gear in a request")
            assert(#asked > 0, "the gear not searched")
            for _, id in ipairs(asked) do assert(id == -2, "a good searched alone: " .. id) end
            -- (one message a frame, as at the minute's limit: the gear gets its turn)
            local request = AH.SearchForItemKeys
            local free
            AH.SearchForItemKeys = function(keys) free = false; request(keys) end
            A.Quiet = function() return free end
            rig.bulks, asked = {}, {}
            for _ = 1, 4 do
                free = true
                tick(1)
            end
            AH.SearchForItemKeys, A.Quiet = request, quiet
            assert(#rig.bulks == 2 and #asked == 2, "gear and request not in turn: " .. #rig.bulks .. " " .. #asked)
            -- (a bid goes only after its own search: the request counts as another one)
            rig.now = rig.now + 6
            page.Update(rig.now)
            assert(A.lastQuery == "browse", "the request not known as the last search")
            fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
            -- (a hit: one single search at once when its price changed; unchanged, none
            -- for 10 s, then one)
            list[1], list[2] = { id = -41, on = true, max = 100 }
            asked = {}
            A.Search = function(id) asked[#asked + 1] = id end
            local hit = { { itemKey = { itemID = -41 }, minPrice = 90, totalQuantity = 5 } }
            tick(6, hit)
            assert(#asked == 0, "a search before the price is known")
            tick(1, hit)
            assert(#asked == 1, "a changed hit not searched at once: " .. #asked)
            tick(1, hit)
            assert(#asked == 1, "an unchanged hit searched within 10 s")
            tick(8, hit)
            assert(#asked == 1, "an unchanged hit searched at 9 s")
            tick(1, hit)
            assert(#asked == 2, "an unchanged hit not searched at 10 s")
            tick(1, { { itemKey = { itemID = -41 }, minPrice = 85, totalQuantity = 5 } })
            local bulks = #rig.bulks
            tick(1, { { itemKey = { itemID = -41 }, minPrice = 85, totalQuantity = 5 } })
            assert(#asked == 3, "a cheaper hit not searched at once: " .. #asked)
            assert(#rig.bulks == bulks, "a bulk request went out before the hit's single search")
            -- (no sound before the single search; the Buy list and the house prices are left alone)
            A.Search = searchItem
            rawset(_G, "PlaySound", function() plays = plays + 1 end)
            A.Settings().watchSound = true
            local shown = { 7 }
            BY.results = shown
            rig.rows = { { 1, 80, 5 } }
            tick(6, { { itemKey = { itemID = -41 }, minPrice = 80, totalQuantity = 5 } })
            assert(plays == 0, "a sound before the single search")
            assert(A.Listed(-41) == nil and BY.results == shown, "the watchlist's answer changed the Buy list or the house prices")
            rig.now = rig.now + 1
            page.Update(rig.now)
            assert(plays == 0, "a sound before its answer")
            rig.answer()
            assert(plays == 1, "no sound once the single search answered: " .. plays)
            tick(6)
            -- (the house closed before the answer: the next visit's first browse is the Buy list's)
            A.Search = function() end
            local sent = #rig.bulks
            for _ = 1, 2 do
                rig.now = rig.now + 1
                page.Update(rig.now)
            end
            assert(#rig.bulks > sent, "no request under way")
            fire("AUCTION_HOUSE_CLOSED")
            assert(not page.Answer(), "an answer still waited for after the house closed")
        end)
        ImprovedForeverAuctionDB.watchlist = kept
        AH.MakeItemKey, AH.SupportsCopperValues, AH.GetItemKeyInfo = makeKey, copper, info
        A.Quiet, A.Search, A.Settings().watchSound = quiet, searchItem, watchSound
        BY.results = results
        rawset(_G, "PlaySound", play)
        -- (the real search of the goods left its listings in the session: the Buy tab's deals read them)
        A.Clear()
        rig.restore()
        if not ok then error(err, 0) end
    end },
    { name = "auction searches a minute", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not (A and A.searchedAt) then return end
        local AH = C_AuctionHouse
        local saved = { AH.IsThrottledMessageSystemReady, AH.SendSearchQuery, A.IsOpen, GetTime, A.searchedAt }
        local t0, now, sent = 5000, 5000, {}
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.SendSearchQuery = function() sent[#sent + 1] = now end
        A.IsOpen = function() return true end
        GetTime = function() return now end
        A.searchedAt = {}
        local function ask(i) A.Search(-100 - i, true, nil, function() end) end
        local function clock(to) now = to end
        local ok, err = pcall(function()
            for i = 1, 89 do
                clock(t0 + (i - 1) * 0.55)
                ask(i)
                assert(#sent == i, "search " .. i .. " of the player's waited")
            end
            fire("AUCTION_HOUSE_CLOSED")
            assert(A.Quiet(), "89 in a minute: the background held")
            clock(t0 + 89 * 0.55)
            ask(90)
            assert(#sent == 90, "the 90th of the player's waited")
            fire("AUCTION_HOUSE_CLOSED")
            assert(not A.Quiet() and not A.Quiet(true), "90 in a minute: the background goes on")
            for i = 91, 100 do
                clock(t0 + (i - 1) * 0.55)
                ask(i)
                assert(#sent == i, "search " .. i .. " of the player's waited for the background")
            end
            fire("AUCTION_HOUSE_CLOSED")
            assert(A.Takes() and A.Free(), "a buy waits for the counter")
            clock(t0 + 55)
            ask(101)
            assert(#sent == 100, "the 101st in a minute went")
            clock(t0 + 59.99)
            fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
            assert(#sent == 100, "sent before the first one is a minute old")
            clock(t0 + 60)
            fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
            assert(#sent == 101, "not sent once the first one is a minute old")
            for j = 1, #sent do
                local n = 0
                for k = 1, #sent do
                    if sent[k] <= sent[j] and sent[j] - sent[k] < 60 then n = n + 1 end
                end
                assert(n <= 100, "more than 100 in a minute at " .. sent[j])
            end
        end)
        fire("AUCTION_HOUSE_CLOSED")
        AH.IsThrottledMessageSystemReady, AH.SendSearchQuery, A.IsOpen, GetTime, A.searchedAt = unpack(saved, 1, 5)
        A.searchedAt = {}
        if not ok then error(err, 0) end
    end },
    -- (the mouse on the Buy list: over a row picks nothing, a click opens its item, in "Below vendor price" a click buys)
    { name = "auction rows with the mouse", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DT, BY, A = IF and IF.AuctionDetail, IF and IF.AuctionBuy, IF and IF.Auction
        if not (DT and BY) then return end
        local AH = C_AuctionHouse
        local row
        for _, f in ipairs(frames) do
            if not row and f.__scripts.OnEnter and f.__scripts.OnClick and rawget(f, "gain") and rawget(f, "deal") then
                row = f
            end
        end
        assert(row, "a list row not found")
        local keys = { { itemID = -31, itemLevel = 0, itemSuffix = 0 }, { itemID = -32, itemLevel = 0, itemSuffix = 0 } }
        local saved = { AH.GetItemKeyInfo, DT.BuyDeal, IF.Input.Pad, BY.results, BY.index, BY.detailFocus, BY.main,
            BY.search, rawget(_G, "AuctionCategories"), rawget(_G, "IsModifierKeyDown") }
        local bought = {}
        AH.GetItemKeyInfo = function() return { isCommodity = false, itemName = "Test", quality = 1 } end
        DT.BuyDeal = function(result) bought[#bought + 1] = result.itemKey.itemID end
        IF.Input.Pad = function() return false end
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        BY.main, BY.search = 1, ""
        local list = { { itemKey = keys[1], minPrice = 50, totalQuantity = 1, under = { { 50, 1 } }, sell = 100 },
            { itemKey = keys[2], minPrice = 60, totalQuantity = 1, under = { { 60, 1 } }, sell = 100 } }
        BY.results = list
        local function click(i)
            row.index = i
            row.__scripts.OnMouseDown(row, "LeftButton")
            row.__scripts.OnMouseUp(row, "LeftButton")
            row.__scripts.OnClick(row, "LeftButton")
        end
        local function open() return DT.Get() and DT.Get().result.itemKey.itemID end
        local ok, err = pcall(function()
            DT.Close(true)
            BY.index, BY.detailFocus = 1, false
            row.index = 2
            row.__scripts.OnEnter(row)
            assert(BY.index == 1, "the mouse over a row picked it")
            click(2)
            assert(BY.index == 2 and open() == -32 and BY.detailFocus, "a click did not open the row's item with the focus")
            assert(#bought == 0, "a click bought outside the deal lists")
            -- (Bargains and Below vendor price: the first click buys, the list keeps the focus)
            DT.Close(true)
            for main = 2, 3 do
                BY.main, BY.index, bought = main, 1, {}
                click(2)
                assert(#bought == 1 and bought[1] == -32 and BY.index == 2 and not BY.detailFocus and not open(),
                    "a click on a deal did not buy once")
            end
            -- (the row says what that press buys: the amount over the list, as far as the money goes)
            local s, money = A.Settings(), rawget(_G, "GetMoney")
            local amount = s.dealAmount
            BY.window:Show()
            BY.tab = "buy"
            BY.results = { { itemKey = keys[1], minPrice = 50, totalQuantity = 7, stacks = true, sell = 100,
                under = { { 50, 3 }, { 60, 4 } } } }
            local function says(want, pick, gold)
                s.dealAmount = pick
                rawset(_G, "GetMoney", function() return gold end)
                BY.Render()
                local text = tostring(BY.listRows[1].buy.text:GetText())
                assert(text:find(want, 1, true), pick .. " with " .. gold .. ": " .. text)
            end
            local ran1, why1 = pcall(function()
                says("Buy 7", "all", 1000)
                says(A.Money(390), "all", 1000)
                says("Buy 5", 5, 1000)
                says(A.Money(270), 5, 1000)
                says("Buy 4", "all", 220)
                says("Not enough money", "all", 49)
                -- (what it gains shown with too little money too; under a vendor's pay both prices, a bargain its scale)
                local r = BY.listRows[1]
                assert(r.gainText:GetText():find(A.Money(310), 1, true) and r.percent:GetText() == "+79%", "the gain: "
                    .. r.gainText:GetText() .. " " .. r.percent:GetText())
                assert(not r.scale:IsShown() and r.mid:IsShown() and r.mid:GetText():find("Vendor " .. A.Money(100), 1, true),
                    "a vendor deal's prices")
                local item = BY.results[1]
                item.sell, item.sells, item.against, item.usual, item.sold, item.soldUnits = nil, 100, "sold", 120, 100, 8
                item.chance, item.deposit, item.gain, item.expected = 0.8, 5, 300, 200
                item.after = { { 90, 2 }, { 110, 9 } }
                says("Buy 7", "all", 1000)
                assert(r.scale:IsShown() and not r.mid:IsShown() and r.qty:GetText():find("8 sold", 1, true), "a bargain's scale")
                assert(r.gainText:GetText():find(A.Money(math.floor(560 * (1 - A.Cut()) - 7 - 390)), 1, true)
                    and r.percent:GetText() == "80%" and r.chance[2]:IsShown(), "a bargain's expected gain and chance")
                assert(r.qty:GetText():find("max +" .. A.Money(math.floor(700 * (1 - A.Cut()) - 390)), 1, true), "its gain if all sell")
                -- (the ones the player has, of its version alone; no room: the last texts left out)
                local mine, width = A.Mine, r.qty.GetStringWidth
                A.Mine = function() return { [-31] = 5, ["-31:22"] = 2 } end
                BY.main = 2
                item.itemKey, item.version = { itemID = -31 }, "22"
                says("Buy 7", "all", 1000)
                local two = r.qty:GetText()
                item.version = "11"
                says("Buy 7", "all", 1000)
                local none = r.qty:GetText()
                item.version = nil
                r.qty.GetStringWidth = function(self) return #self:GetText() * 3 end
                r.name.GetWidth = function() return 150 end
                says("Buy 7", "all", 1000)
                local short = r.qty:GetText()
                A.Mine, r.qty.GetStringWidth, r.name.GetWidth, item.itemKey = mine, width, nil, keys[1]
                assert(two:find("you have 2", 1, true) and not none:find("you have", 1, true), "not its version's: " .. two .. none)
                assert(short:find("max", 1, true) and not short:find("sold", 1, true), "a line past its room: " .. short)
            end)
            s.dealAmount = amount
            rawset(_G, "GetMoney", money)
            assert(ran1, why1)
            BY.results = list
            rawset(_G, "IsModifierKeyDown", function() return true end)
            click(1)
            assert(#bought == 1, "a click with a key held bought")
            rawset(_G, "IsModifierKeyDown", saved[10])
            -- (the row under the mouse looked up without its screen; off the rows none)
            local getTime = GetTime
            local stubs = { BY.Hovering, BY.hover, A.Search, A.Quiet, BY.window.__shown, BY.tab }
            local now, looked, over = 9000, {}, true
            GetTime = function() return now end
            BY.Hovering, BY.hover, BY.tab = function() return over end, row, "buy"
            A.Quiet = function() return false end
            A.Search = function(itemID) looked[#looked + 1] = itemID end
            local ran, why = pcall(function()
                local function frame(t)
                    now = now + t
                    BY.results = list
                    BY.window:GetScript("OnUpdate")(BY.window, t)
                end
                row.index, BY.index, BY.previewOn = 2, 1, nil
                frame(0)
                assert(#looked == 0, "looked up before the mouse rested")
                frame(0.15)
                assert(DT.Get().deal.limit and DT.Get().deal.none, "a row looked up without its limit")
                assert(looked[1] == -32 and BY.index == 1 and DT.Get().deal and not DT.frame:IsShown(),
                    "the row under the mouse not looked up, or with its screen")
                frame(1)
                assert(#looked == 1, "looked up again at once")
                -- (a buy under way keeps its item)
                DT.Get().state, over = "buying", false
                frame(1)
                assert(open() == -32, "the item being bought closed")
                DT.Get().state = nil
                frame(0)
                assert(not open(), "an item kept with the mouse off the rows")
            end)
            GetTime = getTime
            BY.Hovering, BY.hover, A.Search, A.Quiet, BY.window.__shown, BY.tab = unpack(stubs, 1, 6)
            assert(ran, why)
        end)
        AH.GetItemKeyInfo, DT.BuyDeal, IF.Input.Pad, BY.results, BY.index, BY.detailFocus, BY.main, BY.search =
            unpack(saved, 1, 8)
        rawset(_G, "AuctionCategories", saved[9])
        rawset(_G, "IsModifierKeyDown", saved[10])
        DT.Close(true)
        fire("AUCTION_HOUSE_CLOSED")
        if not ok then error(err, 0) end
    end },
    -- (the keyboard's search taken when it closes, the box hidden: not on its OnTextChanged)
    { name = "auction search from the keyboard", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY = IF and IF.AuctionBuy
        if not (BY and BY.searchBox) then return end
        local CK, done = IF.ChatKeyboard, nil
        IF.ChatKeyboard = { Settings = function() return { enabled = true } end,
            Edit = function(_, _, fn) done = fn end, IsOpen = function() return false end }
        local query = BY.Query
        BY.Query = function() end
        local ok, err = pcall(function()
            BY.searchBox:Hide()
            BY.Search()
            done("wild")
            assert(BY.search == "wild", "the keyboard's search not taken: " .. tostring(BY.search))
        end)
        BY.search, BY.Query, IF.ChatKeyboard = "", query, CK
        BY.searchBox:SetText("")
        if not ok then error(err, 0) end
    end },
    -- (Below vendor price between scans: the house browsed since the image
    -- wins; dearer now, gone since, or new)
    { name = "auction below vendor browsed", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local CI, getInfo, AH = C_Item, C_Item.GetItemInfo, C_AuctionHouse
        local makeKey = AH.MakeItemKey
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, 100 end
        AH.MakeItemKey = function(id) return { itemID = id } end
        local ok, err = pcall(function()
            -- (-3 and -4 under a vendor's pay in the image)
            A.Store().image = { at = 1, owners = {}, items = { [-3] = "0,1,0,50,3", [-4] = "0,1,0,60,3" } }
            local function Has(id)
                for _, r in ipairs(A.BelowVendor()) do
                    if r.itemKey.itemID == id then return r end
                end
            end
            assert(Has(-3) and Has(-4), "the image's not listed")
            A.BrowseHouse({ { itemKey = { itemID = -3 }, minPrice = 150 }, { itemKey = { itemID = -2 }, minPrice = 40 } })
            assert(not Has(-3) and Has(-2) and Has(-2).minPrice == 40 and Has(-4), "browsed: dearer or new")
            A.BrowseHouse({ { itemKey = { itemID = -3 }, minPrice = 150 }, { itemKey = { itemID = -2 }, minPrice = 40 } }, true)
            assert(not Has(-4), "gone since, all browsed: still listed")
            -- (the browse kept over a close: the image made again, -4 still gone)
            fire("AUCTION_HOUSE_CLOSED")
            A.Store().image = { at = 1, owners = {}, items = A.Store().image.items }
            assert(not Has(-4) and Has(-2), "the browse lost with a close")
            -- (a later complete browse without -2: gone, not kept from the one before)
            A.BrowseHouse({ { itemKey = { itemID = -3 }, minPrice = 150 } }, true)
            assert(not Has(-2), "an item a complete browse lacks still listed")
            -- (no image yet: browsed, then searched dearer, it goes)
            A.Store().image = nil
            A.BrowseHouse({ { itemKey = { itemID = -5 }, minPrice = 40 } })
            assert(Has(-5), "browsed without an image: not listed")
            local saved = { AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults,
                AH.GetCommoditySearchResultInfo, AH.IsThrottledMessageSystemReady }
            AH.IsThrottledMessageSystemReady = function() return true end
            AH.HasFullCommoditySearchResults = function() return true end
            AH.GetNumCommoditySearchResults = function() return 1 end
            AH.GetCommoditySearchResultInfo = function() return { unitPrice = 150, quantity = 1, auctionID = 1 } end
            A.Search(-5, true, nil, function() end)
            fire("COMMODITY_SEARCH_RESULTS_UPDATED", -5)
            AH.HasFullCommoditySearchResults, AH.GetNumCommoditySearchResults, AH.GetCommoditySearchResultInfo,
                AH.IsThrottledMessageSystemReady = unpack(saved)
            assert(not Has(-5), "searched dearer without an image: still listed")
        end)
        CI.GetItemInfo, AH.MakeItemKey = getInfo, makeKey
        fire("AUCTION_HOUSE_CLOSED")
        A.Store().image, A.Store().browsed, A.Store().browsedAll = nil, nil, nil
        for id = -5, -2 do A.Store().items[id] = nil end
        if not ok then error(err, 0) end
    end },
    -- (Below vendor price with a return: only listings returning the share
    -- count, in the gain and the units; 1% is a copper per silver)
    { name = "auction below vendor return", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local CI, getInfo, AH = C_Item, C_Item.GetItemInfo, C_AuctionHouse
        local makeKey, pct = AH.MakeItemKey, A.Settings().belowPct
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 20, nil, nil, 100 end
        AH.MakeItemKey = function(id) return { itemID = id } end
        local ok, err = pcall(function()
            -- (5 at 90 each, an 11% return; 2 at 98, 2%)
            A.Store().image = { at = 1, owners = {}, items = { [-3] = "0,5,0,450,3;0,2,0,196,3" } }
            local function Row()
                for _, r in ipairs(A.BelowVendor()) do
                    if r.itemKey.itemID == -3 then return r end
                end
            end
            A.Settings().belowPct = 0
            assert(Row() and Row().gain == 54 and Row().units == 7, "any return: not all under a vendor's pay")
            A.Settings().belowPct = 5
            assert(Row() and Row().gain == 50 and Row().units == 5 and Row().minPrice == 90,
                "5%: the 2% listing still counted")
            A.Settings().belowPct = 25
            assert(not Row(), "25%: listed though nothing returns it")
            -- (by the whole gain, or by what it returns)
            A.Settings().belowPct = 0
            A.Store().image = { at = 2, owners = {}, items = { [-3] = "0,9,0,810,3", [-4] = "0,1,0,50,3" } }
            local function First() return A.BelowVendor()[1].itemKey.itemID end
            assert(First() == -3, "not by the gain")
            A.Settings().belowSort = "percent"
            assert(First() == -4, "not by the return")
            A.Settings().belowSort = "gain"
            assert(A.UnderVendor(100, 101, 1) and not A.UnderVendor(101, 102, 1), "1%: not a copper per silver")
        end)
        CI.GetItemInfo, AH.MakeItemKey, A.Settings().belowPct = getInfo, makeKey, pct
        fire("AUCTION_HOUSE_CLOSED")
        A.Settings().belowSort = "gain"
        A.Store().image, A.Store().items[-3], A.Store().items[-4] = nil, nil, nil
        if not ok then error(err, 0) end
    end },
    -- (the item screen: two auctions alike, R2 + Cross buys the first, its
    -- answer leaves one to go)
    { name = "auction item screen buys", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DT, BY = IF and IF.AuctionDetail, IF and IF.AuctionBuy
        if not DT then return end
        local AH, CI = C_AuctionHouse, C_Item
        local key = { itemID = -20, itemLevel = 0, itemSuffix = 0 }
        local names = { "IsThrottledMessageSystemReady", "GetItemKeyInfo", "HasFullItemSearchResults",
            "GetNumItemSearchResults", "GetItemSearchResultInfo", "PlaceBid" }
        local saved, bids = {}, {}
        for _, n in ipairs(names) do saved[n] = AH[n] end
        local savedInfo, savedMoney = CI.GetItemInfo, rawget(_G, "GetMoney")
        local ready = true
        AH.IsThrottledMessageSystemReady = function() return ready end
        AH.GetItemKeyInfo = function() return { isCommodity = false, itemName = "Test", quality = 1 } end
        AH.HasFullItemSearchResults = function() return true end
        AH.GetNumItemSearchResults = function() return 2 end
        AH.GetItemSearchResultInfo = function(_, i)
            return { buyoutAmount = 50, quantity = 1, auctionID = 300 + i, itemKey = key }
        end
        AH.PlaceBid = function(id, price) bids[#bids + 1] = { id, price } end
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, 100 end
        rawset(_G, "GetMoney", function() return 100000 end)
        -- (the window taken as shown, not drawn: the stand-in frames can't lay out its legend)
        local isShown = BY.IsShown
        BY.IsShown = function() return true end
        local getTime0 = GetTime
        local ok, err = pcall(function()
            DT.OpenResult({ itemKey = key })
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            local D = DT.Get()
            assert(D and #D.listings == 2, "the item's listings not in")
            -- (drawn with the pad and the mouse: no error)
            for _, pad in ipairs({ true, false }) do
                local was = IF.Input.Pad
                IF.Input.Pad = function() return pad end
                local drawn, why = pcall(DT.Render)
                IF.Input.Pad = was
                assert(drawn, why)
            end
            -- (its search ended unanswered, another item's taking its place: its list row kept)
            BY.allResults = { { itemKey = key, minPrice = 50, totalQuantity = 2 } }
            DT.Search()
            IF.Auction.Search(-99, true, nil, function() end)
            local kept = #BY.allResults
            BY.allResults = {}
            DT.Search()
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            assert(kept == 1, "an unanswered search dropped the item's row from the list")
            local A = IF.Auction
            local getTime = GetTime
            -- (Cross alone: nothing bought, said how)
            DT.Press("A")
            assert(#bids == 0 and not D.holdStart and D.message:find("Hold ", 1, true), "Cross alone bought")
            BY.armed = true
            -- (a press waiting for the house, a refresh landing before its release, the pressed
            -- auction gone, a dearer one first: nothing bought)
            local info = AH.GetItemSearchResultInfo
            ready = false
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
            DT.Press("A")
            assert(D.holdStart and #bids == 0, "a press sent behind a queued message")
            assert(A.buying(), "a live refresh may go while a press waits")
            ready = true
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
            DT.Search()
            AH.GetItemSearchResultInfo = function(_, i)
                return { buyoutAmount = 500, quantity = 1, auctionID = 400 + i, itemKey = key }
            end
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            DT.Release("A")
            assert(#bids == 0 and D.message:find("is gone", 1, true),
                "a refresh before the release bought another auction: " .. tostring(bids[1] and bids[1][1]))
            AH.GetItemSearchResultInfo = info
            DT.Search()
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            assert(D.listings[1].auctionID == 301, "the listings not back")
            -- (the house busy, a message queued: nothing sent on the press nor the release, said)
            ready = false
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED")
            DT.Press("A")
            assert(D.holdStart and #bids == 0, "a press sent behind a queued message")
            -- (R2 still held: kept for a second, then dropped, said)
            DT.Release("A")
            assert(#bids == 0 and D.holdStart and D.letGo, "a press let go with R2 held not kept")
            GetTime = function() return getTime() + 2 end
            DT.Update(GetTime())
            GetTime = getTime
            assert(#bids == 0 and not D.holdStart and D.message:find("Getting ready", 1, true),
                "busy: " .. tostring(D.message))
            -- (R2 let go too: nothing left to wait for)
            DT.Press("A")
            BY.armed = false
            DT.Release("A")
            BY.armed = true
            assert(#bids == 0 and not D.holdStart and D.message:find("Getting ready", 1, true),
                "let go with nothing held: " .. tostring(D.message))
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_SENT")
            fire("AUCTION_HOUSE_THROTTLED_SYSTEM_READY")
            assert(D.message == nil, "the house free, still said not ready")
            -- (busy, none queued: the press buys, its bid queued behind)
            DT.Press("A")
            ready = true
            assert(#bids == 1 and bids[1][2] == 50 and D.state == "buying", "the first not bought")
            DT.Release("A")
            assert(#bids == 1, "the release bought again")
            -- (a message dropped well after the bid: another's, the bid still awaited)
            GetTime = function() return getTime() + 5 end
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
            GetTime = getTime
            assert(D.state == "buying", "a later drop reset the bid in flight")
            fire("AUCTION_HOUSE_PURCHASE_COMPLETED", bids[1][1])
            assert(D.batch and D.searching and D.message:find("1 more", 1, true),
                "the next alike not searched for: " .. tostring(D.message))
            assert(#D.listings == 1 and D.listings[1].auctionID == 302, "the bought auction still listed")
            -- (the client's own refresh of the item: read, no search of ours)
            local lastQuery = A.lastQuery
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            assert(not D.searching and not D.awaitClient and A.lastQuery == lastQuery,
                "the client's refresh after a buy not read")
            -- (opened again at once: its lookup taken, ready, nothing sent)
            DT.Close(true)
            DT.OpenResult({ itemKey = key })
            assert(not DT.Get().searching and #DT.Get().listings == 1, "a fresh lookup not taken on opening")
            GetTime = function() return getTime() + 5 end
            local idle = not A.buying()
            GetTime = getTime
            assert(idle, "no buy near, the house still kept")
            -- (one row holding 2, a dearer one under it: a buy takes one off it; both bought, a
            -- press too many says so and buys nothing, the one after it the dearer)
            DT.Close(true)
            A.lastQuery = "browse"
            AH.GetItemSearchResultInfo = function(_, i)
                return { buyoutAmount = i == 1 and 50 or 70, quantity = i == 1 and 2 or 1, auctionID = 500 + i, itemKey = key }
            end
            DT.OpenResult({ itemKey = key })
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            D = DT.Get()
            DT.Press("A")
            fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 501)
            assert(#D.listings == 2 and D.listings[1].count == 1, "the row gone after one of two bought")
            local dear = AH.GetItemSearchResultInfo
            AH.GetNumItemSearchResults = function() return 1 end
            AH.GetItemSearchResultInfo = function() return dear(nil, 2) end
            fire("ITEM_SEARCH_RESULTS_UPDATED", key)
            local n = #bids
            DT.Press("A")
            assert(#bids == n and D.message == "No more at that price", "a press too many bought a dearer one")
            DT.Press("A")
            assert(#bids == n + 1 and bids[#bids][2] == 70, "the dearer one not bought once asked for")
            -- (a deal's press before its item is in held, its release says so, nothing bought)
            local deal = { limit = function() return 100 end, most = function() end, none = "none" }
            DT.Close(true)
            A.lastQuery = "browse"
            n = #bids
            DT.BuyDeal({ itemKey = key }, deal)
            D = DT.Get()
            assert(D and D.holdStart and D.quick, "a press before the item is in not held")
            DT.Release("A")
            assert(#bids == n and D.message:find("Getting ready", 1, true), "released early: " .. tostring(D.message))
            -- (looked up already, its search under way: the press held too)
            DT.Close(true)
            A.lastQuery = "browse"
            DT.OpenDeal({ itemKey = key }, deal)
            D = DT.Get()
            DT.BuyDeal({ itemKey = key }, deal)
            assert(D.holdStart and D.quick, "a press while its search is under way not held: " .. tostring(D.message))
        end)
        GetTime = getTime0
        BY.armed = false
        DT.Close(true)
        BY.IsShown = isShown
        for _, n in ipairs(names) do AH[n] = saved[n] end
        CI.GetItemInfo = savedInfo
        rawset(_G, "GetMoney", savedMoney)
        fire("AUCTION_HOUSE_CLOSED")
        IF.Auction.Store().items[-20] = nil
        if not ok then error(err, 0) end
    end },
    -- (a commodity's buttons: what each buys and costs over several price steps)
    { name = "auction amounts", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DT, BY = IF and IF.AuctionDetail, IF and IF.AuctionBuy
        if not DT then return end
        local A, AH, CI = IF.Auction, C_AuctionHouse, C_Item
        local up = { { 12, 18 }, { 6, 20 }, { 30, 25 } }
        local names = { "IsThrottledMessageSystemReady", "GetItemKeyInfo", "HasFullCommoditySearchResults",
            "GetNumCommoditySearchResults", "GetCommoditySearchResultInfo", "StartCommoditiesPurchase",
            "ConfirmCommoditiesPurchase", "CancelCommoditiesPurchase" }
        local saved, asked, confirmed = {}, nil, nil
        for _, n in ipairs(names) do saved[n] = AH[n] end
        local savedInfo, savedMoney, isShown = CI.GetItemInfo, rawget(_G, "GetMoney"), BY.IsShown
        local money = 100000
        AH.IsThrottledMessageSystemReady = function() return true end
        AH.GetItemKeyInfo = function() return { isCommodity = true, itemName = "Cloth", quality = 1 } end
        AH.HasFullCommoditySearchResults = function() return true end
        AH.GetNumCommoditySearchResults = function() return #up end
        AH.GetCommoditySearchResultInfo = function(_, i)
            return { unitPrice = up[i][2], quantity = up[i][1], numOwnerItems = i == 1 and 2 or 0, auctionID = 600 + i }
        end
        AH.StartCommoditiesPurchase = function(_, qty) asked = qty end
        AH.ConfirmCommoditiesPurchase = function(_, qty) confirmed = qty end
        AH.CancelCommoditiesPurchase = function() end
        CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 20, nil, nil, 22 end
        rawset(_G, "GetMoney", function() return money end)
        BY.IsShown = function() return true end
        local ok, err = pcall(function()
            local function Open(qty)
                DT.Close(true)
                A.lastQuery = "browse"
                DT.OpenResult({ itemKey = { itemID = -21 } }, qty)
                fire("COMMODITY_SEARCH_RESULTS_UPDATED", -21)
                return DT.Get()
            end
            -- (two of the twelve at the lowest price are the player's own)
            local D = Open()
            -- (drawn with the pad and the mouse: no error)
            for _, pad in ipairs({ true, false }) do
                local was = IF.Input.Pad
                IF.Input.Pad = function() return pad end
                local drawn, why = pcall(DT.Render)
                IF.Input.Pad = was
                assert(drawn, why)
            end
            assert(D.pick == "all" and D.qty == 10, "not all at the lowest price: " .. tostring(D.qty))
            assert(DT.Cost(10) == 180 and DT.Cost(20) == 180 + 6 * 20 + 4 * 25 and DT.Cost(47) == nil, "a cost is off")
            DT.Press("DOWN")
            assert(D.pick == 1 and D.qty == 1, "down not to the steps")
            for _ = 1, 5 do DT.Press("RIGHT") end
            assert(D.pick == 20 and D.qty == 20, "right not to the last step")
            DT.Press("DOWN")
            DT.Press("RIGHT")
            assert(D.pick == "own" and D.qty == 2, "one's own amount not one up: " .. tostring(D.qty))
            DT.Press("UP")
            assert(D.pick == 20, "up not back to the step left")
            -- (Cross alone nothing; R2 + Cross the amount, then its price confirmed)
            DT.Press("A")
            assert(asked == nil, "Cross alone asked for the price")
            BY.armed = true
            DT.Press("A")
            assert(asked == 20 and D.plan == 400, "not the amount picked: " .. tostring(asked))
            DT.Press("UP")
            assert(D.qty == 20, "the amount changed while it is being bought")
            fire("COMMODITY_PRICE_UPDATED", 20, 400)
            assert(confirmed == 20, "the price in, not bought")
            -- (short of money: all the money buys; not even one: refused)
            money, asked = 100, nil
            assert(Open().qty == 5, "more than the money buys")
            money = 10
            D = Open()
            DT.Press("A")
            assert(asked == nil and D.message == "Not enough money", "bought without the money")
            -- ("Under vendor pay: all of it": every step under 22 each)
            money = 100000
            A.Settings().buyVendorAll = true
            assert(Open().qty == 16, "not all under a vendor's pay")
            A.Settings().buyVendorAll = false
            -- (a task's amount: one's own, no more than are up)
            assert(Open(7).pick == "own" and DT.Get().qty == 7 and Open(99).qty == 46, "the amount asked for not taken")
        end)
        A.Settings().buyVendorAll = false
        BY.armed = false
        DT.Close(true)
        BY.IsShown = isShown
        for _, n in ipairs(names) do AH[n] = saved[n] end
        CI.GetItemInfo = savedInfo
        rawset(_G, "GetMoney", savedMoney)
        fire("AUCTION_HOUSE_CLOSED")
        A.Store().items[-21] = nil
        if not ok then error(err, 0) end
    end },
    -- (gear: a press while the live refresh's answer is out waits for it, then bids on the
    -- auction pressed on at its price, on a release, within a second of the press)
    { name = "auction press behind a refresh", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        local rig = AuctionRig(false)
        local IF, DT, BY, A = ImprovedForever, rig.DT, rig.BY, rig.A
        local ok, err = pcall(function()
            -- (301 at 50, 302 at 60 with row 2 picked, the live refresh sent and not answered)
            local function setup()
                DT.Close(true)
                rig.now = rig.now + 20
                rig.rows = { { 301, 50 }, { 302, 60 } }
                local D = rig.open()
                assert(#D.listings == 2 and DT.Picked(), "listings not in")
                D.row = 2
                rig.now = rig.now + 1
                rig.poll()
                assert(rig.sent() == "Search", "the live refresh not sent")
                assert(not D.searching and not A.lastQuery.answeredAt, "the refresh is not the outstanding one")
                BY.armed = true
                return D
            end
            local function bid() return rig.sent() end
            local D = setup()
            DT.Press("A")
            assert(D.holdStart and bid() == "", "a bid went into the gap")
            -- (a cheaper auction comes in: the pick moves to row 3, nothing goes from the answer itself)
            rig.rows = { { 300, 40 }, { 301, 50 }, { 302, 60 } }
            rig.answer()
            assert(bid() == "" and D.holdStart and D.row == 3, "the answer bid or lost the press")
            DT.Release("A")
            assert(bid() == "PlaceBid:302:60", "not the auction pressed on at its price")
            -- (302 gone: nothing, said; back at 70: nothing)
            for _, row in ipairs({ { 305, 70 }, { 302, 70 } }) do
                D = setup()
                DT.Press("A")
                rig.rows = { { 301, 50 }, row }
                rig.answer()
                DT.Release("A")
                assert(bid() == "" and D.message:find("is gone", 1, true), row[1] .. ": " .. tostring(D.message))
            end
            -- (another one alike moved in front of the one pressed on, in a row: still that one)
            D = setup()
            D.batch = { unit = 60 }
            DT.Press("A")
            rig.rows = { { 301, 50 }, { 304, 60 }, { 302, 60 } }
            rig.answer()
            assert(DT.Picked().auctionID ~= 302, "the pick did not move off the auction pressed on")
            DT.Release("A")
            assert(bid() == "PlaceBid:302:60", "another alike bought")
            -- (Cross let go before the answer, R2 held: kept, bought as R2 is let go, 0.9 s on)
            D = setup()
            DT.Press("A")
            DT.Release("A")
            assert(D.holdStart and D.letGo and bid() == "", "the press let go early not kept")
            rig.answer()
            assert(bid() == "", "the answer bought")
            rig.now = rig.now + 0.9
            BY.armed = false
            DT.Release("RT")
            assert(bid() == "PlaceBid:302:60" and not D.holdStart, "R2's release did not buy")
            -- (1.1 s on: nothing; at another price: nothing)
            -- (also Cross let go at 0.5 s and R2 at 1.2 s: counted from the press)
            for _, case in ipairs({ { 0, 1.1, 60 }, { 0, 0.9, 70 }, { 0.5, 0.7, 60 } }) do
                D = setup()
                DT.Press("A")
                rig.now = rig.now + case[1]
                DT.Release("A")
                rig.rows = { { 301, 50 }, { 302, case[3] } }
                rig.answer()
                rig.now = rig.now + case[2]
                BY.armed = false
                DT.Release("RT")
                assert(bid() == "" and not D.holdStart, "bought late or at another price: " .. table.concat(case, " "))
            end
            -- (the second over with R2 still held: dropped by the frame, the live refresh free again)
            D = setup()
            DT.Press("A")
            DT.Release("A")
            rig.answer()
            assert(not A.Quiet(true), "the kept press does not hold the background")
            rig.now = rig.now + 1.2
            DT.Update(rig.now)
            assert(not D.holdStart and not D.letGo and D.message:find("press again", 1, true), tostring(D.message))
            assert(A.Quiet(true), "the dropped press still holds the live refresh")
            -- (the mouse: no second event, so another click is asked for)
            D = setup()
            IF.Input.Pad = function() return false end
            BY.armed = false
            DT.OpenDeal({ itemKey = rig.key }, { limit = function() return 1000 end, most = function() end, none = "none" })
            DT.BuyDeal({ itemKey = rig.key })
            D = DT.Get()
            BY.MouseUp()
            assert(bid() == "" and not D.holdStart and D.message:find("click again", 1, true), tostring(D.message))
            IF.Input.Pad = function() return true end
        end)
        rig.restore()
        if not ok then error(err, 0) end
    end },
    -- (R2 held: the live refresh goes on, but waits a second after an answer with a new offer)
    { name = "auction live refresh beside R2", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        local rig = AuctionRig(false)
        local DT, BY, A = rig.DT, rig.BY, rig.A
        local ok, err = pcall(function()
            rig.rows = { { 311, 50 } }
            local D = rig.open()
            BY.armed = true
            DT.Press("RT")
            assert(not A.Quiet() and A.Quiet(true), "R2 does not hold the background only")
            rig.poll()
            assert(rig.sent() == "Search", "no live refresh with R2 held")
            -- (the same auctions: the next goes as soon as REFRESH_EVERY is over)
            rig.answer()
            rig.now = rig.now + 0.7
            rig.poll()
            assert(rig.sent() == "Search", "the same auctions held the refresh back")
            -- (a new auctionID: none for a second, then one)
            rig.rows = { { 311, 50 }, { 312, 55 } }
            rig.answer()
            rig.now = rig.now + 0.7
            rig.poll()
            assert(rig.sent() == "", "a new offer did not hold the refresh")
            rig.now = rig.now + 0.4
            rig.poll()
            assert(rig.sent() == "Search", "the refresh not back after the second")
        end)
        rig.restore()
        if not ok then error(err, 0) end
    end },
    -- (a price trail: old points dropped but the one held into the window; drawn with gaps and a max)
    { name = "auction price trail", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local AC = IF and IF.AuctionChart
        if not AC then return end
        local points = { { 0, 5 }, { 10, 6 }, { 50, 7 }, { 60 }, { 65, 4 } }
        AC.TrimTrail(points, 70)
        assert(#points == 4 and points[1][1] == 10, "trimmed: " .. #points)
        AC.TrimTrail(points, 71)
        assert(#points == 3 and points[1][1] == 50, "the point held past its time kept: " .. #points)
        local trail = AC.Trail(rawget(_G, "UIParent"))
        trail:SetSize(300, 20)
        local function Shown()
            local n = 0
            for _, t in ipairs(frames) do
                if t.__parent == trail and t:IsShown() then n = n + 1 end
            end
            return n
        end
        -- (two prices, a line and a dot each; none up between them, so no step)
        trail:Draw(points, 71)
        assert(Shown() == 4, "parts: " .. Shown())
        trail:Draw({}, 71, 5)
        assert(Shown() == 0, "an empty trail drawn")
    end },
    -- (the price steps: same prices together, cheapest first, at most n; the bars' status row and fit)
    { name = "auction offer steps", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Auction and IF.AuctionChart and IF.AuctionChart.Offers) then return end
        local A, AC = IF.Auction, IF.AuctionChart
        local steps = A.OfferSteps({ { unit = 5, count = 2, own = 1 }, { unit = 5, count = 3 }, { unit = 7, count = 4 },
            { unit = 9, count = 1 }, { unit = 11, count = 1 } }, 3)
        assert(#steps == 3 and steps[1].unit == 5 and steps[1].count == 5 and steps[1].own == 1
            and steps[2].count == 4 and steps[3].unit == 9, "steps: " .. #steps)
        -- (ten steps and the status row take 151 px, without it 138, and never more rows than the room has)
        assert(AC.OffersHeight(10, true) == 151 and AC.OffersHeight(10, false) == 138, "height")
        assert(AC.OffersFit(151) == 10 and AC.OffersFit(1000) == 10, "ten steps do not fit")
        assert(AC.OffersHeight(AC.OffersFit(100), true) <= 100 and AC.OffersFit(5) == 0, "fit over the room")
        -- (the widest bar spans the room)
        local f = AC.Offers(rawget(_G, "UIParent"))
        f:SetWidth(300)
        f:Draw({ { unit = 5, count = 5, own = 0 }, { unit = 7, count = 2, own = 0 } }, { left = 1 })
        local widest = 0
        for _, t in ipairs(frames) do
            if t.__parent == f and t:IsShown() and t.__h == 9 then widest = math.max(widest, t.__w) end
        end
        -- (the room is 300 - 84 - 80 - 8)
        assert(widest == 128, "widest bar " .. widest)
        -- (no padding: ten steps and the status row take 143; the status row comes after every step)
        assert(AC.OffersHeight(10, true, 0) == 143 and AC.OffersFit(143, 0) == 10 and AC.OffersFit(142, 0) == 9, "pad 0 height")
        for _, t in ipairs(frames) do
            if t.__parent == f then
                t.SetPoint = function(self, _, _, _, _, y) self.__y = y end
            end
        end
        f:Draw({ { unit = 5, count = 5, own = 0 }, { unit = 7, count = 2, own = 0 } }, { status = "scan 1 min ago" })
        local statusY, lastPrice
        for _, t in ipairs(frames) do
            local s = rawget(t, "__text")
            if t.__parent == f and type(s) == "string" and t:IsShown() then
                if s:find("scan 1 min ago", 1, true) then statusY = t.__y end
                if s:find("7", 1, true) then lastPrice = t.__y end
            end
        end
        assert(statusY and lastPrice and statusY < lastPrice, "status row not after the last step: " .. tostring(statusY) .. " / " .. tostring(lastPrice))
        -- (no status: no row for it)
        f:Draw({ { unit = 5, count = 5, own = 0 } }, {})
        for _, t in ipairs(frames) do
            local s = rawget(t, "__text")
            -- (a shown text with nothing in it is a status row drawn without a status; bars have a size)
            if t.__parent == f and t:IsShown() then assert(type(s) == "string" or t.__h, "status row without a status") end
        end
    end },
    -- (the age of the prices: "live" only while the view's refresh answers, else the scan's age)
    { name = "auction age badge", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        local rig = AuctionRig(true)
        local DT, A, BY = rig.DT, rig.A, rig.BY
        local AH = C_AuctionHouse
        local store = A.Store()
        local savedTime, savedAt, savedSend = time, store.scannedAt, AH.SendBrowseQuery
        local savedCats = rawget(_G, "AuctionCategories")
        local savedState = { BY.passFrom, BY.answerAt, BY.sweeping, BY.sweepMore, BY.backAt, BY.main, BY.sub,
            BY.subsub, BY.search, BY.swept, BY.detailFocus, BY.queryWaiting, BY.searching, BY.toCheck }
        local ok, err = pcall(function()
            local now = rig.now
            store.scannedAt = nil
            assert(A.AgeBadge(nil) == nil, "a badge with no scan")
            time = function() return 100000 end
            store.scannedAt = 100000 - 14 * 60
            assert(A.AgeBadge(nil):find("scan 14 min ago", 1, true), tostring(A.AgeBadge(nil)))
            assert(A.AgeBadge(now - 0.4):find("live · ≤ 0.4 s", 1, true), tostring(A.AgeBadge(now - 0.4)))
            assert(A.AgeBadge(now - 1.4):find("live · ≤ 1.4 s", 1, true), tostring(A.AgeBadge(now - 1.4)))
            local function Info()
                for _, f in ipairs(frames) do
                    local t = rawget(f, "__text")
                    if type(t) == "string" and t:find("Lowest", 1, true) and not t:find("Sold", 1, true) and f:IsVisible() then return t end
                end
            end
            rig.rows = { { 601, 18, 12 } }
            local D = rig.open(5)
            rig.now = rig.now + 1
            rig.poll()
            rig.answer()
            DT.Render()
            assert(A.LiveSince(D.watch, A.Listed(D.itemID)), "not live while it answers")
            assert(Info() and Info():find("live", 1, true), "item screen: no live badge: " .. tostring(Info()))
            -- (no answer past LIVE_STALE: the scan's age)
            rig.now = rig.now + A.LIVE_STALE + 1
            assert(not A.LiveSince(D.watch, A.Listed(D.itemID)), "live without an answer")
            DT.Update(rig.now)
            assert(Info() and not Info():find("live", 1, true), "stale: still live: " .. tostring(Info()))
            -- (the watch stopped right after an answer)
            rig.poll()
            rig.answer()
            assert(A.LiveSince(D.watch, A.Listed(D.itemID)), "not live after the answer")
            A.StopWatch(D.watch)
            assert(not A.LiveSince(D.watch, A.Listed(D.itemID)), "live with the watch stopped")
            -- (gear: Sell asks with an item level, its filtered copy keeps the answer time)
            rig.poll()
            rig.answer()
            -- (a listing of gear: its own level, so that the filter builds a copy)
            local lvl = 7
            A.Listed(D.itemID)[1].itemLevel = lvl
            assert(A.Listed(D.itemID, lvl) ~= A.Listed(D.itemID), "no filtered copy")
            assert(A.Listed(D.itemID, lvl).at == A.Listed(D.itemID).at, "a gear filter lost the answer time")
            A.Watch(D.watch)
            assert(A.LiveSince(D.watch, A.Listed(D.itemID, lvl)), "gear: not live")
            assert(A.WatchBadge(D.watch, D.itemID, lvl):find("live", 1, true), "gear: no live badge")
            -- (Buy's "ours" status: live while the browse answers, not while its queries only go out)
            local function Status()
                for _, f in ipairs(frames) do
                    local t = rawget(f, "__text")
                    if type(t) == "string" and (t:find("live ·", 1, true) or t:find("scan 14 min ago", 1, true)) and not t:find("Lowest", 1, true) then return t end
                end
                return nil
            end
            local function Window() BY.window:GetScript("OnUpdate")(BY.window, 0.1) end
            DT.Close(true)
            rawset(_G, "AuctionCategories", { { name = "Weapons" } })
            BY.main, BY.sub, BY.subsub, BY.search, BY.swept, BY.detailFocus, BY.queryWaiting = 2, 1, 1, "", true, false, false
            BY.searching, BY.toCheck = false, {}
            assert(BY.OursShown(), "no list of ours shown")
            AH.SendBrowseQuery = function() BY.resent = (BY.resent or 0) + 1 end
            BY.resent = 0
            -- (a deal's message said a moment ago would hide the badge)
            DT.Say(nil)
            assert(not DT.Said(), "a message still said")
            BY.passFrom, BY.answerAt, BY.sweeping, BY.sweepMore, BY.backAt = rig.now, rig.now, true, false, rig.now
            Window()
            assert(Status() and Status():find("live ·", 1, true), "ours: no live badge: " .. tostring(Status()))
            -- (no answer: the lost part's query goes out again every SWEEP_LOST, yet the badge falls back)
            for _ = 1, 3 do
                rig.now = rig.now + 6
                Window()
            end
            assert(BY.resent > 0, "the lost browse was not sent again")
            assert(Status() and not Status():find("live ·", 1, true), "ours: live without an answer: " .. tostring(Status()))
        end)
        time, store.scannedAt = savedTime, savedAt
        AH.SendBrowseQuery, BY.resent = savedSend, nil
        rawset(_G, "AuctionCategories", savedCats)
        BY.passFrom, BY.answerAt, BY.sweeping, BY.sweepMore, BY.backAt, BY.main, BY.sub, BY.subsub, BY.search,
            BY.swept, BY.detailFocus, BY.queryWaiting, BY.searching, BY.toCheck = unpack(savedState, 1, 14)
        rig.restore()
        if not ok then error(err, 0) end
    end },
    -- (a price that rose in the 500 ms before a press is asked about, a later one is bought)
    { name = "auction price jump", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        local IF = ImprovedForever
        local ok, err
        for _, commodity in ipairs({ false, true }) do
            local rig = AuctionRig(commodity)
            local DT, BY = rig.DT, rig.BY
            -- (before: 5 at 18, then 20; gear 311 at 50)
            local before = commodity and { { 601, 18, 12 }, { 602, 20, 6 } } or { { 311, 50 } }
            local after = commodity and { { 601, 25, 12 }, { 602, 20, 6 } } or { { 311, 80 } }
            local bought = commodity and "StartCommoditiesPurchase:-41:5" or "PlaceBid:311:80"
            ok, err = pcall(function()
                -- (the jump comes in at t, the press follows after delay)
                local function pressed(delay, rows)
                    DT.Close(true)
                    rig.now = rig.now + 20
                    rig.rows = before
                    local D = rig.open(commodity and 5 or nil)
                    rig.rows = rows or after
                    DT.Search()
                    rig.answer()
                    rig.calls = {}
                    rig.now = rig.now + delay
                    BY.armed = true
                    DT.Press("A")
                    return D
                end
                local D = pressed(0.4)
                assert(IF.AuctionConfirm.IsShown() and D.state == "ask" and rig.sent() == "", "400 ms: not asked: " .. tostring(IF.AuctionConfirm.IsShown()) .. " "
                    .. tostring(D.state) .. " [" .. rig.sent() .. "] " .. tostring(D.message))
                IF.AuctionConfirm.Cancel()
                assert(rig.sent() == "" and not D.state, "Don't buy bought")
                DT.Press("A")
                assert(rig.sent() == bought and not IF.AuctionConfirm.IsShown(), "pressed again: not bought")
                D = pressed(0.4)
                IF.AuctionConfirm.Accept()
                assert(not commodity or rig.calls[1] and rig.calls[1][4] == 20, "not the price shown")
                assert(rig.sent() == bought, "Buy in the question did not buy")
                D = pressed(0.6)
                assert(not IF.AuctionConfirm.IsShown() and rig.sent() == bought, "600 ms: asked or not bought")
                -- (a price that fell: no question)
                D = pressed(0.1, commodity and { { 601, 10, 12 } } or { { 311, 30 } })
                assert(not IF.AuctionConfirm.IsShown(), "a price that fell asked")
                if commodity then
                    -- (more units at a dearer price, the amount's cost the same)
                    D = pressed(0.1, { { 601, 18, 12 }, { 602, 20, 6 }, { 603, 30, 50 } })
                    assert(not IF.AuctionConfirm.IsShown(), "more units asked")
                end
            end)
            rig.restore()
            if not ok then break end
        end
        if not ok then error(err, 0) end
    end },
    -- (a commodity's price asked ahead on R2: A buys on it with no second request)
    { name = "auction price asked ahead", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        local IF = ImprovedForever
        local rig = AuctionRig(true)
        local DT, BY = rig.DT, rig.BY
        local ok, err = pcall(function()
            local function setup(rows)
                DT.Close(true)
                rig.now = rig.now + 20
                rig.rows = rows or { { 601, 18, 12 }, { 602, 20, 6 } }
                rig.open(5)
                BY.armed = true
                return DT.Get()
            end
            -- (R2 asks, its answer alone buys nothing; A confirms with no second request)
            local D = setup()
            DT.Press("RT")
            assert(rig.sent() == "StartCommoditiesPurchase:-41:5", "R2 did not ask the price")
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            assert(rig.sent() == "" and D.ahead.total == 90, "the answer alone bought or was lost")
            DT.Press("A")
            assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:5", "A did not confirm the price asked ahead")
            -- (the listings cheaper than the quote by then: asked anew)
            D = setup()
            DT.Press("RT")
            rig.sent()
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            rig.rows = { { 601, 10, 12 } }
            DT.Search()
            rig.answer()
            rig.calls = {}
            DT.Press("A")
            assert(rig.sent() == "StartCommoditiesPurchase:-41:5", "a dearer quote than the listings was confirmed")
            -- (R2 and A before the answer: one request, confirmed on the answer)
            D = setup()
            DT.Press("RT")
            DT.Press("A")
            assert(rig.sent() == "StartCommoditiesPurchase:-41:5", "a second request")
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:5", "not confirmed on the answer")
            -- (another amount with the request unanswered: no second one until it is in)
            D = setup()
            DT.Press("RT")
            rig.sent()
            DT.Press("RIGHT")
            assert(D.qty == 6 and rig.sent() == "", "a second request with the first unanswered")
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            DT.Press("RIGHT")
            assert(D.qty == 7 and rig.sent() == "StartCommoditiesPurchase:-41:7", "no request for the new amount")
            -- (the server's total over the plan: asked; behind the window nothing is confirmed)
            for _, accept in ipairs({ true, false }) do
                D = setup()
                DT.Press("A")
                rig.sent()
                fire("COMMODITY_PRICE_UPDATED", 24, 120)
                assert(IF.AuctionConfirm.IsShown() and D.state == "confirm", "a dearer total not asked")
                DT.Update(rig.now + 0.1)
                assert(rig.sent() == "", "confirmed behind the window")
                if accept then
                    IF.AuctionConfirm.Accept()
                    assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:5", "Buy did not confirm")
                else
                    IF.AuctionConfirm.Cancel()
                    assert(rig.sent() == "CancelCommoditiesPurchase" and not D.state, "Don't buy did not drop it")
                end
            end
            -- (a dropped message: the unanswered request cancelled, the next amount asked)
            D = setup()
            DT.Press("RT")
            rig.sent()
            fire("AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED")
            DT.Press("RIGHT")
            assert(D.qty == 6 and rig.sent() == "CancelCommoditiesPurchase StartCommoditiesPurchase:-41:6",
                "the dropped request still holds the next")
            -- (no price to be had for one only asked ahead: nothing said, nothing searched)
            D = setup()
            DT.Press("RT")
            rig.sent()
            fire("COMMODITY_PRICE_UNAVAILABLE")
            assert(not D.ahead and not D.message and rig.sent() == "", "a price asked ahead taken for a buy that failed")
            -- (a press that waits ends with the next one, also when that one is refused)
            D = setup()
            local takes = rig.A.Takes
            rig.A.Takes = function() return false end
            DT.Press("A")
            assert(D.holdStart, "the press does not wait")
            rig.money = 1
            DT.Press("A")
            assert(D.message == "Not enough money" and not D.holdStart, "a refused press left the one before waiting")
            rig.A.Takes, rig.money = takes, 1000000
            DT.Release("A")
            assert(rig.sent() == "", "a release bought what a press before asked for")
            -- (in the list: another button drops it)
            D = setup()
            rig.A.Takes = function() return false end
            DT.Press("A")
            rig.BY.detailFocus = false
            rig.BY.Press("DOWN")
            rig.A.Takes = takes
            assert(not D.holdStart, "a press waits on after the list moved")
            DT.Release("RT")
            assert(rig.sent() == "", "bought a row the player left")
            -- (a search with the buy's request out keeps it asked)
            D = setup()
            DT.Press("A")
            rig.sent()
            DT.Search()
            rig.answer()
            rig.sent()
            DT.Press("RIGHT")
            assert(rig.sent() == "", "a second request after a search")
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            assert(D.ahead.total == 90 and D.ahead.qty == 5, "the answer lost")
            -- (a second press while the request is out keeps the plan)
            D = setup()
            rig.now = rig.now + 5
            rig.poll()
            DT.Press("A")
            rig.sent()
            local plan = D.plan
            rig.rows = { { 601, 40, 12 } }
            rig.answer()
            assert(D.state == "quote" and D.listings[1].unit == 40, "the refresh did not come in")
            DT.Press("A")
            assert(D.plan == plan, "a second press raised the plan")
            -- (the answer arriving under the jump question is kept)
            D = setup()
            DT.Press("RT")
            rig.sent()
            D.state = "ask"
            fire("COMMODITY_PRICE_UPDATED", 18, 90)
            assert(D.ahead and D.ahead.total == 90, "the answer under the question lost")
        end)
        rig.restore()
        if not ok then error(err, 0) end
    end },
    -- (the next buy right after the last: what was bought out of the list at
    -- once, no search of the list, never a dearer auction)
    { name = "auction next after a buy", fn = function()
        if not (ImprovedForever and ImprovedForever.AuctionDetail) then return end
        for _, commodity in ipairs({ false, true }) do
            local rig = AuctionRig(commodity)
            local DT, BY, A, AH = rig.DT, rig.BY, rig.A, C_AuctionHouse
            local after, browse, left = C_Timer.After, AH.SendBrowseQuery, A.Left
            local browsed, kept, timers = 0, nil, {}
            -- (a delayed list search counts too: runs once, in searches())
            C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
            AH.SendBrowseQuery = function() browsed = browsed + 1 end
            A.Left = function(id, l) kept = #l return left(id, l) end
            local function setup(rows, qty)
                DT.Close(true)
                rig.now = rig.now + 20
                rig.rows = rows
                rig.open(qty)
                BY.armed, BY.detailFocus = true, true
                BY.allResults = { { itemKey = rig.key, minPrice = rows[1][2], totalQuantity = 99 } }
                return DT.Get()
            end
            local function press()
                DT.Press("A")
                DT.Release("A")
                return rig.sent()
            end
            local function searches()
                local run = timers
                timers = {}
                for _, fn in ipairs(run) do fn() end
                return browsed > 0 or BY.queryWaiting or rig.sent() ~= ""
            end
            local ok, err = pcall(function()
                if commodity then
                    local D = setup({ { 600, 17, 2, 2 }, { 601, 18, 10 }, { 602, 20, 6 } })
                    assert(D.qty == 10 and press() == "StartCommoditiesPurchase:-41:10", "all at the lowest not asked")
                    -- (the server's total under the plan of 180: what was paid is kept)
                    fire("COMMODITY_PRICE_UPDATED", 17, 170)
                    rig.sent()
                    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 601)
                    fire("COMMODITY_PURCHASE_SUCCEEDED")
                    assert(#D.listings == 2 and D.listings[1].auctionID == 600 and D.listings[2].count == 6,
                        "the units bought not out of the listings once")
                    assert(not D.searching and D.qty == 6 and BY.allResults[1].totalQuantity == 8 and kept == 2,
                        "the next not ready")
                    assert(not searches(), "a search after a buy")
                    -- (a press at once on what is dearer now: asked; later it buys)
                    rig.now = rig.now + 0.3
                    assert(press() == "" and ImprovedForever.AuctionConfirm.IsShown(), "dearer units bought unasked right after")
                    ImprovedForever.AuctionConfirm.Cancel()
                    rig.now = rig.now + 0.3
                    assert(press() == "StartCommoditiesPurchase:-41:6", "the next not asked for")
                    -- (a buy answered once another item is up: that one's units stay)
                    D = setup({ { 621, 18, 12 } })
                    fire("COMMODITY_PURCHASE_SUCCEEDED")
                    assert(#D.listings == 1 and D.listings[1].count == 12 and not D.message, "another item's buy taken off this one")
                    -- (its live refresh goes on by itself)
                    D = setup({ { 611, 18, 12 } })
                    assert(press() == "StartCommoditiesPurchase:-41:12", "the last ones not asked for")
                    fire("COMMODITY_PRICE_UPDATED", 18, 216)
                    fire("COMMODITY_PURCHASE_SUCCEEDED")
                    assert(#D.listings == 0 and #BY.allResults == 0, "an item bought out still in the list")
                    rig.sent()
                    rig.now = rig.now + 2
                    rig.poll()
                    assert(rig.sent() == "Search", "the item not looked up after the buy")
                else
                    local D = setup({ { 301, 50 }, { 302, 50 }, { 303, 70 } })
                    assert(press() == "PlaceBid:301:50", "the first not bought")
                    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 301)
                    assert(#D.listings == 2 and D.listings[1].auctionID == 302 and BY.allResults[1].totalQuantity == 2,
                        "the bought auction still listed")
                    assert(not searches(), "a search after a buy")
                    -- (pressed before the client's refresh, bought on the release after it)
                    rig.rows = { { 302, 50 }, { 303, 70 } }
                    DT.Press("A")
                    assert(D.holdStart and rig.sent() == "", "a bid before the refresh")
                    rig.answer()
                    DT.Release("A")
                    assert(rig.sent() == "PlaceBid:302:50", "the next alike not bought")
                    fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 302)
                    assert(press() == "" and D.message == "No more at that price", "a dearer one bought")
                    -- (the rest of a row under another ID: at the same price only)
                    for i, price in ipairs({ 50, 70 }) do
                        local id = 500 + i * 10
                        D = setup({ { id, 50, 2 } })
                        press()
                        fire("AUCTION_HOUSE_PURCHASE_COMPLETED", id + 5)
                        fire("AUCTION_HOUSE_PURCHASE_COMPLETED", id)
                        DT.Press("A")
                        rig.rows = { { id + 1, price } }
                        rig.answer()
                        DT.Release("A")
                        local sent = rig.sent()
                        assert(sent == (price == 50 and "PlaceBid:" .. id + 1 .. ":50" or ""), "the rest of a row: " .. sent)
                    end
                end
            end)
            C_Timer.After, AH.SendBrowseQuery, A.Left = after, browse, left
            BY.allResults = {}
            rig.restore()
            if not ok then error(err, 0) end
        end
    end },
    -- (the Sell tab's buttons: the price, the amount; Cross alone never posts)
    -- (a deal: one press buys the cheapest up to its limit, the amount and the
    -- money, nothing dearer and nothing asked)
    { name = "auction deal buys up to its limit", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.AuctionDetail) then return end
        local rig = AuctionRig(true)
        local DT, BY, A = rig.DT, rig.BY, rig.A
        local limit, most = 200, nil
        local deal = { limit = function() return limit end, most = function() return most end, none = "none that cheap" }
        local shown, was = 0, IF.AuctionConfirm.Show
        IF.AuctionConfirm.Show = function() shown = shown + 1 end
        local function press(version)
            DT.Close(true)
            A.lastQuery = "browse"
            DT.OpenDeal({ itemKey = rig.key, version = version }, deal)
            if DT.Get().searching then rig.answer() end
            rig.now = rig.now + 20
            rig.calls = {}
            DT.BuyDeal({ itemKey = rig.key, version = version }, deal)
            return rig.sent()
        end
        local ok, err = pcall(function()
            rig.rows = { { 1, 100, 5, 2 }, { 2, 150, 4 }, { 3, 201, 9 } }
            assert(press() == "StartCommoditiesPurchase:-41:7", "not all up to the limit, ours left out")
            most = 4
            assert(press() == "StartCommoditiesPurchase:-41:4", "not the amount")
            most, rig.money = nil, 3 * 100 + 2 * 150 + 149
            assert(press() == "StartCommoditiesPurchase:-41:5", "more than the money pays, or less")
            rig.money = 99
            assert(press() == "" and DT.Get().message == "Not enough money", tostring(DT.Get().message))
            rig.money, limit = 100000, 99
            assert(press() == "" and DT.Get().message == "none that cheap", tostring(DT.Get().message))
            limit = nil
            assert(press() == "", "bought without a limit")
            -- (the server's price: a copper over the listings' isn't bought nor asked, theirs is)
            limit = 200
            press()
            fire("COMMODITY_PRICE_UPDATED", 130, 3 * 100 + 4 * 150 + 1)
            assert(not rig.sent():find("Confirm", 1, true) and shown == 0 and DT.Get().state == nil,
                "dearer at the server: bought or asked")
            assert(DT.Get().message:find("went up", 1, true), tostring(DT.Get().message))
            rig.answer()
            press()
            fire("COMMODITY_PRICE_UPDATED", 129, 3 * 100 + 4 * 150)
            assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:7", "the price listed not bought")
            -- (another row's press while this one is bought: not taken, this one kept)
            DT.BuyDeal({ itemKey = { itemID = -49, itemLevel = 0, itemSuffix = 0 } }, deal)
            assert(DT.Get().itemID == -41 and DT.Get().state == "buying", "a buy under way dropped for another")
            fire("COMMODITY_PURCHASE_SUCCEEDED")
            assert(DT.Said():find("Bought 7", 1, true) and #DT.Get().listings == 2, tostring(DT.Said()))
            DT.Close(true)
            assert(DT.Said():find("Bought 7", 1, true), "what was bought not said once its row is left")
        end)
        rig.restore()
        local gear = AuctionRig(false)
        rig, limit, most = gear, 100, nil
        DT, BY, A = gear.DT, gear.BY, gear.A
        local ok2, err2 = pcall(function()
            gear.rows = { { 1, 90 }, { 2, 100 }, { 3, 101 } }
            assert(press() == "PlaceBid:1:90", "not the cheapest")
            fire("AUCTION_HOUSE_PURCHASE_COMPLETED", 1)
            assert(DT.Said():find("1 more", 1, true), tostring(DT.Said()))
            gear.rows = { { 4, 101 } }
            gear.now = gear.now + 1
            DT.Update(gear.now)
            gear.answer()
            gear.calls = {}
            DT.BuyDeal({ itemKey = gear.key }, deal)
            assert(gear.sent() == "" and DT.Said() == "none that cheap", "a dearer auction bought: " .. tostring(DT.Said()))
            -- (one version's deal: another's cheaper auction left)
            gear.rows = { { 5, 50, 1, A.VersionLink(40, "11") }, { 6, 95, 1, A.VersionLink(40, "22") } }
            assert(press("22") == "PlaceBid:6:95", "another version bought: " .. gear.sent())
        end)
        gear.restore()
        IF.AuctionConfirm.Show = was
        if not ok then error(err, 0) end
        if not ok2 then error(err2, 0) end
    end },
    -- (the watchlist: the items that are on searched in turn, a press buys one
    -- item up to its max, without a max nothing)
    { name = "auction watchlist", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local WL = IF and IF.AuctionWatchlist
        if not WL then return end
        local AH = C_AuctionHouse
        local rig = AuctionRig(true)
        local DT, BY, A = rig.DT, rig.BY, rig.A
        local makeKey, db = AH.MakeItemKey, rawget(_G, "ImprovedForeverAuctionDB")
        local quiet, searchItem = A.Quiet, A.Search
        AH.MakeItemKey = function(id) return { itemID = id, itemLevel = 0, itemSuffix = 0 } end
        local kept, copper = db and db.watchlist, AH.SupportsCopperValues
        AH.SupportsCopperValues = function() return true end
        ImprovedForeverAuctionDB = db or {}
        ImprovedForeverAuctionDB.watchlist = nil
        local ok, err = pcall(function()
            local page
            for _, t in ipairs(BY.TABS) do
                if t.key == "watch" then page = t end
            end
            assert(page == WL, "no Watchlist tab")
            if not page.frame then page.frame = page.Build(CreateFrame("Frame")) end
            BY.tab = "watch"
            page.Show()
            WL.Toggle(-41)
            WL.Toggle(-42)
            WL.Toggle(-43)
            local list = ImprovedForeverAuctionDB.watchlist
            assert(#list == 3 and WL.Has(-42) and list[1].on and not list[1].max, "not kept in the saved variables")
            WL.Toggle(-42)
            assert(#list == 2 and not WL.Has(-42), "not taken off")
            WL.Toggle(-42)
            list[2].on = false
            page.Render()
            page.Hints()
            page.MouseHints()
            -- (the goods that are on in one request; one off never; none while the house is busy)
            local asked = {}
            A.Search = function(id, commodity, _, fn) asked[#asked + 1] = id end
            for _ = 1, 4 do
                rig.now = rig.now + 1
                page.Update(rig.now)
            end
            assert(#asked == 0, "searched without a hit: " .. table.concat(asked, " "))
            assert(#rig.bulks == 1 and #rig.bulks[1] == 2 and rig.bulks[1][1].itemID == -41
                and rig.bulks[1][2].itemID == -42, "the goods not asked in one request")
            A.Quiet = function() return false end
            page.Update(rig.now + 1)
            assert(#asked == 0 and #rig.bulks == 1, "asked while the house is busy")
            A.Quiet, A.Search = quiet, searchItem
            -- (a sound as one that is on, picked or not, comes to its max, once until that is gone; off: none)
            local play, plays, heard = rawget(_G, "PlaySound"), 0, {}
            rawset(_G, "PlaySound", function() plays = plays + 1 end)
            A.Quiet = function() return true end
            local prices = { 100, 80, 80, 100, 80 }
            for _, on in ipairs({ true, false }) do
                A.Settings().watchSound, list[1].max = on, 90
                for _, price in ipairs(prices) do
                    A.Search = function(id, commodity, _, fn)
                        if id ~= -41 then return end
                        rig.rows = { { 1, price, 5 } }
                        searchItem(id, commodity, nil, fn)
                        rig.answer()
                    end
                    -- (the price in the request's answer, then its single search)
                    rig.now = rig.now + 5
                    page.Update(rig.now)
                    rig.browse = { { itemKey = { itemID = -41 }, minPrice = price, totalQuantity = 5 } }
                    if on then fire("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED") end
                    rig.now = rig.now + 5
                    page.Update(rig.now)
                    heard[#heard + 1] = plays
                end
            end
            rawset(_G, "PlaySound", play)
            A.Quiet, A.Search, list[1].max = quiet, searchItem, nil
            assert(table.concat(heard, " ") == "0 1 1 1 2 2 2 2 2 2", "the sound: " .. table.concat(heard, " "))
            -- (its listings in: the max starts at the lowest price, a step up or down)
            rig.rows = { { 1, 100, 5 }, { 2, 150, 4 }, { 3, 300, 9 } }
            A.Search(-41, true, nil, function() end)
            rig.answer()
            page.StickStep(-5)
            assert(page.FocusedItem() == -41, "not the first one picked: " .. tostring(page.FocusedItem()))
            rig.calls = {}
            BY.armed = true
            page.Press("RT")
            page.Press("A")
            assert(rig.sent() == "" and DT.Said():find("Set a max", 1, true), "bought without a max")
            BY.armed = false
            page.Press("RIGHT")
            assert(list[1].max == 100, "the max doesn't start at the lowest: " .. tostring(list[1].max))
            page.Press("RIGHT")
            assert(list[1].max == 110, "not a step up: " .. tostring(list[1].max))
            for _ = 1, 4 do page.Press("RIGHT") end
            page.Press("A")
            assert(not list[1].on, "Cross alone doesn't turn it off")
            page.Press("A")
            -- (a press held with nothing at the max: nothing sent, that item alone searched;
            -- let go once a price is there: bought. R2 let go first counts as well)
            list[1].max = 90
            for _, last in ipairs({ "A", "RT" }) do
                rig.calls, BY.armed = {}, true
                page.Press("RT")
                for _ = 1, 20 do page.Press("A") page.Release("A") end
                assert(rig.sent() == "" and not DT.Get(), "a press with nothing to buy did something")
                page.Press("A")
                asked, A.Search = {}, function(id) asked[#asked + 1] = id end
                for _ = 1, 3 do
                    rig.now = rig.now + 1
                    page.Update(rig.now)
                end
                A.Search = searchItem
                assert(table.concat(asked, " ") == "-41 -41 -41", "not that item alone: " .. table.concat(asked, " "))
                rig.rows = { { 1, 80, 5 }, { 2, 150, 4 } }
                A.Search(-41, true, nil, function() end)
                rig.answer()
                rig.calls = {}
                page.Update(rig.now)
                page.Update(rig.now)
                assert(rig.sent() == "", "bought while the press is held")
                if last == "RT" then BY.armed = false end
                page.Release(last)
                assert(rig.sent() == "StartCommoditiesPurchase:-41:5", last .. " let go: not bought")
                fire("COMMODITY_PRICE_UPDATED", 80, 400)
                assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:5", "not confirmed")
                fire("COMMODITY_PURCHASE_SUCCEEDED")
                page.Release("A")
                BY.armed = false
                page.Update(rig.now)
                assert(not rig.sent():find("Purchase", 1, true) and not DT.Get(), "a second buy from one press")
                rig.now = rig.now + 5
                rig.rows = { { 1, 100, 5 }, { 2, 150, 4 }, { 3, 300, 9 } }
                A.Search(-41, true, nil, function() end)
                rig.answer()
            end
            -- (the mouse the same on the row's Buy field; let go beside it: nothing)
            local pad, row = IF.Input.Pad, nil
            for _, t in ipairs(frames) do
                if t.entry == list[1] and t.buy and t.trail then row = t end
            end
            IF.Input.Pad = function() return false end
            local over = true
            row.buy.IsMouseOver = function() return over end
            for _, beside in ipairs({ true, false }) do
                rig.rows = { { 1, 100, 5 } }
                A.Search(-41, true, nil, function() end)
                rig.answer()
                rig.calls, over = {}, true
                row.__scripts.OnMouseDown(row, "LeftButton")
                rig.rows = { { 1, 80, 5 } }
                A.Search(-41, true, nil, function() end)
                rig.answer()
                rig.calls, over = {}, not beside
                row.__scripts.OnMouseUp(row, "LeftButton")
                assert(rig.sent() == (beside and "" or "StartCommoditiesPurchase:-41:5"), "the mouse let go")
            end
            fire("COMMODITY_PRICE_UPDATED", 80, 400)
            fire("COMMODITY_PURCHASE_SUCCEEDED")
            IF.Input.Pad = pad
            page.Update(rig.now)
            DT.Close(true)
            rig.now = rig.now + 5
            rig.rows = { { 1, 100, 5 }, { 2, 150, 4 }, { 3, 300, 9 } }
            A.Search(-41, true, nil, function() end)
            rig.answer()
            list[1].max = 150
            -- (R2 not held: none in front, the round has the house)
            A.Quiet = function() return false end
            page.Update(rig.now)
            page.Update(rig.now + 1)
            assert(not DT.Get(), "the pick in front without R2")
            A.Quiet = quiet
            -- (R2 asks the price ahead, another item searched since or not; Cross buys:
            -- all at 150 or less, nothing at 300)
            A.lastQuery = "browse"
            rig.calls = {}
            BY.armed = true
            page.Press("RT")
            assert(rig.sent() == "StartCommoditiesPurchase:-41:9", "R2: not all up to the max asked for")
            fire("COMMODITY_PRICE_UPDATED", 122, 5 * 100 + 4 * 150)
            page.Press("A")
            assert(rig.sent() == "ConfirmCommoditiesPurchase:-41:9", "Cross: not bought")
            -- (R2 let go: the item kept till its buy is through)
            BY.armed = false
            rig.now = rig.now + 1
            page.Update(rig.now)
            assert(DT.Busy(), "the buy's item dropped with R2")
            fire("COMMODITY_PURCHASE_SUCCEEDED")
            assert(DT.Said():find("Bought 9", 1, true), tostring(DT.Said()))
            page.Update(rig.now)
            assert(not DT.Get(), "the item kept in front with R2 let go")
            -- (L3: its screen over the list, the round rests; Circle back to the same row)
            page.Press("LS")
            assert(DT.Get() and not DT.Get().deal and DT.ItemID() == -41, "L3 doesn't open the item")
            assert(page.Hints():find("Back", 1, true), "the legend isn't the item screen's")
            asked, A.Search = {}, function(id) asked[#asked + 1] = id end
            A.Quiet = function() return true end
            page.Update(rig.now + 60)
            A.Quiet, A.Search = quiet, searchItem
            assert(#asked == 0 and DT.Get(), "the list goes on under the item's screen")
            assert(page.Press("B") and not DT.Get(), "Circle doesn't go back to the list")
            assert(page.FocusedItem() == -41 and list[1].on and list[1].max == 150, "not the same row again")
            -- (down to none again; X takes it off)
            for _ = 1, 40 do page.Press("LEFT", true) if not list[1].max then break end end
            assert(not list[1].max, "the max never back to none")
            page.Press("X")
            assert(#list == 2 and not WL.Has(-41), "Square doesn't take it off")
            assert(page.Press("B") == false, "Circle taken")
        end)
        A.Quiet, A.Search, AH.MakeItemKey, AH.SupportsCopperValues = quiet, searchItem, makeKey, copper
        WL.Hide()
        rig.restore()
        ImprovedForeverAuctionDB.watchlist = kept
        rawset(_G, "ImprovedForeverAuctionDB", db)
        if not ok then error(err, 0) end
        -- (an item's screen: X puts it on the watchlist and off again, no search sent)
        local rig2 = AuctionRig(true)
        rig2.rows = { { 1, 100, 5 } }
        local ok2, err2 = pcall(function()
            rig2.open()
            rig2.DT.Press("X")
            assert(WL.Has(-41) and rig2.DT.Hints():find("Unwatch", 1, true), "not on the watchlist")
            rig2.DT.Press("X")
            assert(not WL.Has(-41) and rig2.sent() == "", "not off again, or searched")
        end)
        rig2.restore()
        if not ok2 then error(err2, 0) end
    end },
    -- (what a deal list buys at: what A.UnderVendor and the Bargains share take, no copper more)
    { name = "auction deal limits", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local CI, getInfo = C_Item, C_Item.GetItemInfo
        local s = A.Settings()
        local pct, share, history, sold = s.belowPct, s.bargainShare, A.History, A.Store().sold
        local ok, err = pcall(function()
            for _, sell in ipairs({ 1, 2, 99, 100, 101, 12345 }) do
                CI.GetItemInfo = function() return nil, nil, nil, nil, nil, nil, nil, 1, nil, nil, sell end
                for _, p in ipairs({ 0, 1, 5, 25 }) do
                    s.belowPct = p
                    local limit = A.VendorLimit(-61) or 0
                    assert((limit == 0 or A.UnderVendor(limit, sell, p)) and not A.UnderVendor(limit + 1, sell, p),
                        "sells for " .. sell .. " at " .. p .. "%: " .. limit)
                end
            end
            CI.GetItemInfo = getInfo
            s.bargainShare = 30
            A.Store().image = { at = 1, owners = {}, items = { [-62] = "0,1,0,10,3;0,50,0,5000,3;0,50,0,5050,3;0,50,0,5100,3;0,50,0,5150,3" } }
            A.History = function(id)
                return id == -62 and { { day = 1, lowest = 101 }, { day = 2, lowest = 101 }, { day = 3, lowest = 101 } } or {}
            end
            A.Store().sold, A.Store().watched = { [-62] = { [A.Today() - 1] = "9:900" } }, { [A.Today()] = 60 }
            local limit = A.BargainLimit(-62)
            assert(limit == 70 and A.BargainAgainst(-62, limit) and not A.BargainAgainst(-62, limit + 1),
                "against what it sells for: " .. tostring(limit))
            assert(A.BargainLimit(-63) == nil, "no listing known")
        end)
        CI.GetItemInfo, s.belowPct, s.bargainShare = getInfo, pct, share
        A.History, A.Store().sold, A.Store().image, A.Store().watched = history, sold, nil, nil
        if not ok then error(err, 0) end
    end },
    { name = "auction sell buttons", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local ST, BY, A = IF and IF.AuctionSellTab, IF and IF.AuctionBuy, IF and IF.Auction
        if not ST then return end
        local AH, CI, CC = C_AuctionHouse, C_Item, C_Container
        local names = { "IsSellItemValid", "GetItemCommodityStatus", "PostCommodity", "CalculateCommodityDeposit",
            "SupportsCopperValues" }
        local saved, posts = {}, {}
        for _, n in ipairs(names) do saved[n] = rawget(AH, n) end
        local slots, item, info, id = CC.GetContainerNumSlots, CC.GetContainerItemInfo, CI.GetItemInfo, CI.GetItemID
        local location, suggest, judge = rawget(_G, "ItemLocation"), A.Suggest, IF.ItemValue.Judge
        local getTime, now, held, link = GetTime, 5000, 34, "A"
        AH.IsSellItemValid = function() return true end
        AH.GetItemCommodityStatus = function() return Enum.ItemCommodityStatus.Commodity end
        AH.CalculateCommodityDeposit = function() return 5 end
        AH.SupportsCopperValues = function() return true end
        AH.PostCommodity = function(_, duration, qty, price) posts[#posts + 1] = { duration, qty, price } end
        CC.GetContainerNumSlots = function(bag) return bag == 0 and 1 or 0 end
        CC.GetContainerItemInfo = function() return { itemID = -31, stackCount = held, iconFileID = 1, quality = 1, hyperlink = link } end
        CI.GetItemInfo = function() return "Cloth", nil, 1, nil, nil, nil, nil, 20, nil, nil, 2 end
        CI.GetItemID = function() return -31 end
        rawset(_G, "ItemLocation", { CreateFromBagAndSlot = function() return { IsValid = function() return true end } end })
        A.Suggest = function() return 119, { { key = "undercut", price = 119 }, { key = "match", price = 155 } }, nil, "undercut" end
        IF.ItemValue.Judge = function() return { verdict = "unknown", why = "" } end
        GetTime = function() return now end
        local duration = A.Settings().duration
        local act, hints
        local ok, err = pcall(function()
            ST.Build(CreateFrame("Frame"))
            ST.Show()
            local function Post()
                now = now + 1
                local before = #posts
                ST.Press("A")
                return posts[before + 1]
            end
            -- (its prices not looked up yet: not posted)
            BY.armed = true
            assert(not Post(), "posted before its prices are in")
            ST.Refresh()
            BY.armed = false
            A.Listed, hints = function() return {} end, A.Listed
            ST.Show()
            for _, pad in ipairs({ true, false }) do
                local was = IF.Input.Pad
                IF.Input.Pad = function() return pad end
                local drawn, why = pcall(function() ST.Render() ST.Hints() end)
                IF.Input.Pad = was
                assert(drawn, why)
            end
            assert(not Post(), "Cross alone posted")
            BY.armed = true
            local p = Post()
            assert(p and p[2] == 34 and p[3] == 119, "not all of it at the suggested price")
            -- (right: the next price there is, none listed to match; L1: one, a stack, all)
            ST.Press("RIGHT")
            ST.Press("LB")
            p = Post()
            assert(p[2] == 1 and p[3] == 155, "not one at the match price: " .. p[2] .. " at " .. p[3])
            ST.Press("LB")
            assert(Post()[2] == 20, "not a stack")
            -- (fewer left than a stack: all of them)
            held = 12
            ST.Refresh()
            assert(Post()[2] == 12, "more than are left")
            -- (Triangle: one's own price, from where it was; right raises it, kept for the next time)
            ST.Press("Y")
            assert(Post()[3] == 155, "one's own price not from the one picked")
            ST.Press("RIGHT")
            assert(Post()[3] == 170 and A.MyPrice(-31) == 170, "one's own price not a step up: " .. posts[#posts][3])
            ST.Press("Y")
            assert(Post()[3] == 119, "not back to the suggested price")
            -- (typed with the mouse)
            ST.Typed(200)
            ST.Sell()
            now = now + 1
            BY.armed = false
            ST.Sell()
            assert(posts[#posts][3] == 200, "the click on the box didn't post the typed price")
            -- (S-193: under the vendor price, 2 each here: a red line, and a question before anything is sent)
            local C = IF.AuctionConfirm
            local left = Up(ST.Render, "left", 2)
            local function press()
                now = now + 1
                BY.armed = true
                ST.Press("A")
                now = now + 1   -- (time to read a question before it is accepted)
            end
            local function asked(why)
                assert(C.IsShown(), why)
            end
            held = 12
            ST.Refresh()
            ST.Typed(1)
            local n = #posts
            press()
            assert(#posts == n, "posted under the vendor price without asking")
            asked("no question under the vendor price")
            ST.Render()
            assert(tostring(left.warn:GetText()):find("Below the vendor price", 1, true), "no red line under the vendor price")
            C.Cancel()
            assert(#posts == n and not C.IsShown(), "B posted")
            -- (S-271: twelve listings, the longest info: the narrow chart left, ten bars right,
            -- the info under both. The Sell tab at the game's 920 x 600 window: the left side is 534 px high,
            -- the info's bottom 262 px over its bottom, the chart's and bars' top 60 under its top)
            do
                local P2, AC, Asale, Aelse = Up(ST.Render, "P", 2), IF.AuctionChart, A.SaleText, A.ElsewhereText
                local Amarket, Abadge = A.Price, A.WatchBadge
                local oldListings, oldSearched, oldSearching = P2.listings, P2.searched, P2.searching
                P2.listings = {}
                for i = 1, 12 do P2.listings[i] = { unit = 100 + i, count = 3 + i, own = i % 3 } end
                A.ElsewhereText = function() return "a line of elsewhere" end
                A.Price = function() return 110 end
                A.WatchBadge = function() return "scan 14 min ago" end
                left.GetTop = function() return 534 end
                left.info.GetTop = function(self) return 262 + self:GetHeight() end
                local anchors = {}
                local chartPoint, offersPoint, chartNarrow = left.chart.SetPoint, left.offers.SetPoint, left.chart.SetNarrow
                left.chart.SetPoint = function(self, point, rel, rp, x, y)
                    anchors.chart[point] = { rel = rel, rp = rp, x = x, y = y }
                    return chartPoint(self, point, rel, rp, x, y)
                end
                left.offers.SetPoint = function(self, point, rel, rp, x, y)
                    anchors.offers[point] = { rel = rel, rp = rp, x = x, y = y }
                    return offersPoint(self, point, rel, rp, x, y)
                end
                left.chart.SetNarrow = function(self, on) anchors.narrow = on return chartNarrow(self, on) end
                local function Render(sale)
                    A.SaleText = function() return sale end
                    anchors = { chart = {}, offers = {} }
                    ST.Render()
                end
                -- (the longest sale speed, wrapped to three lines, and a one-line one: ten steps in both)
                for _, sale in ipairs({ "yours in 5 h at this price|nwraps on|nto a third line", "yours in 5 h at this price" }) do
                    Render(sale)
                    local info = tostring(left.info:GetText())
                    local infoTop = 262 + left.info:GetHeight()
                    local offH = left.offers:GetHeight()
                    assert(left.offers:IsShown(), "no bars")
                    assert(offH / 13 - 1 == 10, "steps: " .. (offH / 13 - 1))
                    assert(offH == AC.OffersHeight(10, true, 0) and offH == 143, "bars height " .. offH)
                    -- (the bars end above the info, the chart's bottom sits on the info's top)
                    assert(534 - 60 - offH >= infoTop + 4, "bars over the info: " .. offH)
                    assert(anchors.chart.BOTTOMLEFT.rel == left.info and anchors.chart.BOTTOMLEFT.y == 4, "chart not on the info")
                    -- (narrow chart a third wide, bars from its right edge + 8 to the column's right - 10)
                    assert(anchors.narrow == true and left.chart:GetWidth() == 136 and not anchors.chart.TOPRIGHT, "chart not narrow")
                    local at, right = anchors.offers.TOPLEFT, anchors.offers.TOPRIGHT
                    assert(at.rel == left.chart and at.rp == "TOPRIGHT" and at.x == 8 and at.y == 0, "bars not beside the chart")
                    assert(right.rel == left and right.x == -10 and right.y == -60, "bars' right edge")
                    assert(10 + left.chart:GetWidth() + at.x < 430 + right.x, "bars outside the column")
                    -- (nothing of the bars' block repeated in the info)
                    assert(not info:find("Lowest", 1, true) and not info:find("offers,", 1, true) and not info:find("usual", 1, true)
                        and not info:find("scan 14", 1, true), "info repeats the bars: " .. info)
                    local status
                    for _, t in ipairs(frames) do
                        local s = rawget(t, "__text")
                        if t.__parent == left.offers and type(s) == "string" then
                            if s:find("scan 14 min ago", 1, true) then status = t end
                        end
                    end
                    assert(status and status:IsShown(), "the age badge is not in the bars' block")
                end
                -- (a re-search over the listings: the bars' status row says so)
                P2.searching = true
                Render("yours in 5 h at this price")
                local checking
                for _, t in ipairs(frames) do
                    local s = rawget(t, "__text")
                    if t.__parent == left.offers and type(s) == "string" and s:find("checking...", 1, true) then checking = t end
                end
                assert(checking and checking:IsShown(), "no (checking...) in the bars' status")
                P2.searching = nil
                -- (bars wanted but no room: the info takes back its line 1)
                left.GetTop = function() return nil end
                Render("yours in 5 h at this price")
                assert(not left.offers:IsShown() and tostring(left.info:GetText()):find("scan 14 min ago", 1, true),
                    "no room: info line 1 gone: " .. tostring(left.info:GetText()))
                left.GetTop = function() return 534 end
                -- (no listings: the old look, full-width chart, line 1 back in the info)
                P2.listings = {}
                P2.searched = true
                Render("yours in 5 h at this price")
                assert(not left.offers:IsShown(), "bars with nothing up")
                assert(tostring(left.info:GetText()):find("None listed now", 1, true), "no 'None listed now'")
                P2.searched, P2.searching = nil, true
                Render("yours in 5 h at this price")
                assert(tostring(left.info:GetText()):find("Checking", 1, true), "no 'Checking'")
                P2.searching = nil
                Render("yours in 5 h at this price")
                assert(anchors.narrow == false and anchors.chart.TOPRIGHT and anchors.chart.TOPRIGHT.rel == -10, "chart not full width")
                assert(tostring(left.info:GetText()):find("scan 14 min ago", 1, true), "info line 1 gone: " .. tostring(left.info:GetText()))
                A.SaleText, A.ElsewhereText, A.Price, A.WatchBadge = Asale, Aelse, Amarket, Abadge
                P2.listings, P2.searched, P2.searching = oldListings, oldSearched, oldSearching
                left.chart.SetPoint, left.offers.SetPoint, left.chart.SetNarrow = nil, nil, chartNarrow
                left.GetTop = nil
                left.info.GetTop = nil
            end
            press()
            asked("a new press after B didn't ask again")
            C.Accept()
            assert(#posts == n + 1 and posts[#posts][3] == 1, "A didn't post at the price shown")
            press()
            asked("no question the third time")
            ST.Refresh()
            C.Accept()
            assert(#posts == n + 2, "A after the bags were read again posted nothing")
            press()
            asked("no question the fourth time")
            held = 3
            ST.Refresh()
            C.Accept()
            assert(#posts == n + 2 and Up(ST.Render, "P", 2).message == "The item moved: press again", "an item with fewer left than asked about was posted")
            held = 12
            ST.Refresh()
            ST.Typed(1)
            press()
            asked("no question the fifth time")
            CI.GetItemID = function() return -99 end
            C.Accept()
            CI.GetItemID = function() return -31 end
            assert(#posts == n + 2, "another item was posted")
            press()
            asked("no question after the item came back")
            C.Hide()
            assert(not C.IsShown())
            press()
            asked("a hidden question (combat) blocked the next press")
            C.Cancel()
            -- (the same question for the mouse)
            now = now + 1
            BY.armed = false
            ST.Sell()
            asked("the mouse wasn't asked")
            C.Cancel()
            assert(#posts == n + 2, "the mouse's B posted")
            now = now + 1
            ST.Sell()
            now = now + 1
            C.Accept()
            assert(#posts == n + 3 and posts[#posts][3] == 1, "the mouse's A didn't post")
            -- (at the vendor price: unasked; the server's own warning may follow the question)
            ST.Typed(2)
            now = now + 1
            ST.Sell()
            assert(#posts == n + 4 and not C.IsShown() and posts[#posts][3] == 2, "a price at the vendor's was asked")
            local sent = 0
            AH.PostCommodity = function() sent = sent + 1 return true end
            ST.Typed(1)
            press()
            C.Accept()
            asked("the server's warning didn't follow")
            C.Cancel()
            -- (the bags read again while the server's warning is up: A still confirms, and nothing stays pending)
            local confirmed, confirm = 0, AH.ConfirmPostCommodity
            AH.ConfirmPostCommodity = function() confirmed = confirmed + 1 end
            press()
            C.Accept()
            asked("no warning for the refresh case")
            ST.Refresh()
            C.Accept()
            assert(confirmed == 1, "A after a refresh didn't confirm the server's warning")
            -- (S-193: another link in the slot while the server's warning is up: nothing is confirmed)
            press()
            C.Accept()
            asked("no warning for the link case")
            link = "B"
            ST.Refresh()
            C.Accept()
            link = "A"
            assert(confirmed == 1 and Up(ST.Render, "P", 2).message == "The item moved: press again", "another link was confirmed")
            ST.Refresh()
            -- (S-193: a second tap right after the question opened doesn't accept it)
            n = sent
            now = now + 1
            BY.armed = true
            ST.Press("A")
            asked("no vendor question for the double press")
            BY.Press("A")
            assert(sent == n and C.IsShown(), "the second tap of a double press accepted the question")
            now = now + 1
            BY.Press("A")
            assert(sent == n + 1, "A after the gap didn't send")
            C.Cancel()
            -- (S-193: the entry changes while the question is open: the second tap shows the same question, posts nothing)
            AH.PostCommodity = function(_, duration, qty, price) posts[#posts + 1] = { duration, qty, price } end
            ST.SetDuration(1)
            ST.SetAmount("all")
            ST.Typed(1)
            local m = #posts
            now = now + 1
            ST.Press("A")
            asked("no question for the changed-entry check")
            local totalValue, receiptLines = Up(C.Show, "totalValue", 0), Up(C.Show, "receiptLines", 0)
            local function shown()
                return receiptLines[1].value:GetText() .. "|" .. receiptLines[2].value:GetText() .. "|" .. totalValue:GetText()
            end
            local before = shown()
            assert(before:find(A.Money(1), 1, true) and before:find(A.Money(12), 1, true), "unexpected question: " .. before)
            ST.Typed(200)
            ST.SetAmount("one")
            ST.SetDuration(2)
            now = now + 0.2
            BY.Press("A")
            assert(#posts == m and C.IsShown(), "the second tap posted or dropped the question")
            assert(shown() == before, "the question changed with the entry: " .. shown() .. " vs " .. before)
            now = now + 1
            BY.Press("A")
            assert(#posts == m + 1 and posts[#posts][1] == 1 and posts[#posts][2] == 12 and posts[#posts][3] == 1, "the accept didn't post the first press's values")
            -- (a press 0.2 s after an accepted question isn't taken: it would sell the next item)
            local m = #posts
            now = now + 0.2
            ST.Press("A")
            assert(#posts == m and not C.IsShown(), "a press right after the accept posted again")
            -- (no item data when the bags were read: its vendor price is looked up before the question)
            AH.PostCommodity = function(_, duration, qty, price) posts[#posts + 1] = { duration, qty, price } end
            CI.GetItemInfo = function() end
            ST.Refresh()
            ST.Typed(1)
            m = #posts
            press()
            assert(#posts == m and not C.IsShown(), "posted at 1 with the vendor price unknown")
            CI.GetItemInfo = function() return "Cloth", nil, 1, nil, nil, nil, nil, 20, nil, nil, 2 end
            press()
            asked("no question once the vendor price is known")
            C.Cancel()
            AH.ConfirmPostCommodity = confirm
            BY.armed = false
        end)
        IF.AuctionConfirm.Hide()
        BY.armed = false
        if hints then A.Listed = hints end
        A.SetMyPrice(-31, nil)
        A.Settings().duration = duration
        ST.Hide()
        for _, n in ipairs(names) do AH[n] = saved[n] end
        CC.GetContainerNumSlots, CC.GetContainerItemInfo, CI.GetItemInfo, CI.GetItemID = slots, item, info, id
        rawset(_G, "ItemLocation", location)
        A.Suggest, IF.ItemValue.Judge, GetTime = suggest, judge, getTime
        fire("AUCTION_HOUSE_CLOSED")
        if not ok then error(err, 0) end
    end },
    -- (the Auctions tab: Cross alone never cancels, the mouse is asked first; both views drawn)
    { name = "auction cancel", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local OW, BY = IF and IF.AuctionOwned, IF and IF.AuctionBuy
        if not OW then return end
        local AH = C_AuctionHouse
        local names = { "GetOwnedAuctions", "GetItemKeyInfo", "CanCancelAuction", "CancelAuction", "GetCancelCost" }
        local saved, gone = {}, {}
        for _, n in ipairs(names) do saved[n] = rawget(AH, n) end
        AH.GetOwnedAuctions = function()
            return { { auctionID = 71, itemKey = { itemID = -41 }, quantity = 1, status = Enum.AuctionStatus.Sold, buyoutAmount = 9 },
                { auctionID = 72, itemKey = { itemID = -41 }, quantity = 2, status = 0, buyoutAmount = 9, timeLeftSeconds = 900 } }
        end
        AH.GetItemKeyInfo = function() return { itemName = "Bar", quality = 1 } end
        AH.CanCancelAuction = function() return true end
        AH.CancelAuction = function(id) gone[#gone + 1] = id end
        AH.GetCancelCost = function() return 3 end
        local ok, err = pcall(function()
            OW.Build(CreateFrame("Frame"))
            OW.Show()
            fire("OWNED_AUCTIONS_UPDATED")
            for _, view in ipairs({ "LB", "RB" }) do
                OW.Press(view)
                for _, pad in ipairs({ true, false }) do
                    local was = IF.Input.Pad
                    IF.Input.Pad = function() return pad end
                    local drawn, why = pcall(function() OW.Render() OW.Hints() end)
                    IF.Input.Pad = was
                    assert(drawn, why)
                end
            end
            -- (in "My sales" nothing cancels)
            OW.Press("LB")
            OW.Press("DOWN")
            OW.Press("RB")
            BY.armed = true
            OW.Press("A")
            OW.Press("LB")
            BY.armed = false
            OW.Press("A")
            assert(#gone == 0 and OW.message:find("Hold", 1, true), "Cross alone or My sales cancelled")
            OW.AskCancel()
            assert(#gone == 0 and IF.AuctionConfirm.IsShown(), "the mouse's click not asked first")
            IF.AuctionConfirm.Cancel()
            assert(#gone == 0, "Keep cancelled it")
            OW.AskCancel()
            IF.AuctionConfirm.Accept()
            assert(#gone == 1 and gone[1] == 72, "Cancel it didn't")
            -- (the game's event for a sale is not our cancel)
            fire("AUCTION_CANCELED", 71)
            assert(not (OW.message or ""):find("Cancelled", 1, true), "a sale shown as cancelled")
            fire("AUCTION_CANCELED", 72)
            assert((OW.message or ""):find("Cancelled", 1, true), "our cancel not shown")
            BY.armed = true
            OW.Press("A")
            assert(#gone == 2, "R2 + Cross didn't cancel")
            OW.Press("UP")
            OW.Press("A")
            assert(#gone == 2, "a sold one cancelled")
            -- (undercut: left up where the new price brings less than a vendor pays)
            local A, info = IF.Auction, C_Item.GetItemInfo
            local s = A.Settings()
            local latest, floor = A.Latest, s.vendorFloor
            A.Latest = function() return A.Today(), 3 end
            local rows
            for i = 1, 60 do
                local name, value = debug.getupvalue(OW.Render, i)
                if name == "rows" then rows = value end
            end
            local function State(vendor, on)
                s.vendorFloor = on
                C_Item.GetItemInfo = function() return "Bar", nil, 1, nil, nil, nil, nil, 1, nil, nil, vendor end
                OW.Render()
                local text = ""
                for _, r in ipairs(rows) do text = text .. (r:IsShown() and r.state:GetText() or "") end
                return text
            end
            local fine, why = pcall(function()
                assert(State(1, true):find("Undercut", 1, true), "undercut over the floor")
                assert(State(500, true):find("Keep: ", 1, true) and not State(500, true):find("Undercut", 1, true), "not kept")
                assert(State(500, false):find("Undercut", 1, true), "kept with the floor off")
            end)
            A.Latest, s.vendorFloor, C_Item.GetItemInfo = latest, floor, info
            assert(fine, why)
        end)
        BY.armed = false
        OW.Hide()
        for _, n in ipairs(names) do AH[n] = saved[n] end
        fire("AUCTION_HOUSE_CLOSED")
        if not ok then error(err, 0) end
    end },
    -- (the filter drawer: all of it inside the window; the module's settings: each in one group, the
    -- configuration window's tab with only the switch and where the rest is)
    { name = "auction filters and settings", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY, G = IF and IF.AuctionBuy, IF and IF.AuctionEditor
        if not BY then return end
        assert(BY.filtersNeed <= BY.H - 30 - 36, "the filters need " .. BY.filtersNeed .. " px, more than their panel")
        local page
        for _, t in ipairs(BY.TABS) do
            if t.key == "settings" then page = t end
        end
        local s = IF.Auction.Settings()
        local undercut, buy = s.undercut, s.buy
        local ok, err = pcall(function()
            page.Build(CreateFrame("Frame"))
            page.Show()
            local seen = 0
            for _ = 1, 5 do
                page.Render()
                page.Hints()
                seen = seen + #G:Fields()
                page.Press("RB")
            end
            assert(seen == 20, "settings not in a group: " .. seen .. " of 20 found")
            -- (Triangle: back to the default)
            s.undercut = "5%"
            page.Press("RB")
            page.Press("RB")
            for i, item in ipairs(G:Fields()) do
                if item.key == "undercut" then
                    for _ = 2, i do page.Press("DOWN") end
                end
            end
            page.Press("Y")
            assert(s.undercut == "1", "not back to the default: " .. s.undercut)
            local tab
            for _, t in ipairs(IF.Menu.TABS) do
                if t.key == "auction" then tab = t.page end
            end
            s.buy = true
            assert(#tab:Fields() == 2, "more than the switch and where the rest is")
            s.buy = false
            assert(#tab:Fields() == 21,"with the window off not all of them: " .. #tab:Fields())
        end)
        s.undercut, s.buy = undercut, buy
        page.Hide()
        if not ok then error(err, 0) end
    end },
    -- (the drawer on the Buy tab: opened, ticked, reset with the pad and the mouse, the list asked for at once)
    -- (the profession window's Add Task: R2 held + Cross on a recipe of the list, Cross alone never)
    { name = "auction add task press", fn = function()
        local TC = rawget(_G, "ImprovedForever") and ImprovedForever.TaskCraft
        if not TC then return end
        local names = { "ProfessionsFrame", "SmartNavigation", "IsKeyDown" }
        local saved, down, opened = {}, {}, {}
        for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
        local watch
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            if fn and debug.getinfo(fn).source:find("TaskCraft") then watch = fn end   -- (the last: its panel's came first)
        end
        assert(watch, "no watch")
        rawset(_G, "IsKeyDown", function(key) return down[key] or false end)
        local info = { recipeID = 77 }
        local row = { GetElementData = function() return { GetData = function() return { recipeInfo = info } end } end }
        local window = CreateFrame("Frame")
        window:Show()
        window.CraftingPage = { RecipeList = window, IsShown = function() return true end }
        window.craftingPageFooter = { isShown = true, inputLegend = window }
        rawset(_G, "ProfessionsFrame", window)
        rawset(_G, "SmartNavigation", { GetCurrentButton = function() return { GetParent = function() return row end } end })
        local open = TC.Open
        TC.Open = function(id) opened[#opened + 1] = id end
        local button = _G.ImprovedForeverAddTaskButton
        local anchored
        local setPoint = button.SetPoint
        button.SetPoint = function(self, point, rel, ...) anchored = rel setPoint(self, point, rel, ...) end
        local ok, err = pcall(function()
            local function Tap() down.PAD1 = true watch() watch() down.PAD1 = nil watch() end
            watch()
            Tap()
            assert(#opened == 0, "Cross alone opened Add Task")
            down.PADRTRIGGER = true
            watch()
            Tap()
            assert(#opened == 1 and opened[1] == 77, "R2 held + Cross opened " .. #opened)
            -- (R2 still held: the Cross that adds the task and closes the panel doesn't open it again)
            local panel = _G.ImprovedForeverTask
            panel:Show()
            watch()
            down.PAD1 = true
            panel:Hide()
            watch()
            down.PAD1 = nil
            watch()
            assert(#opened == 1, "the press that closed the panel opened it again")
            info = nil
            Tap()
            assert(#opened == 1, "opened off a recipe")
            -- (a recipe shown, the cursor off the list: the pad's R2 + Cross opens the shown one)
            local shownID = 88
            local form = CreateFrame("Frame")
            form.GetRecipeInfo = function() return shownID and { recipeID = shownID } end
            window.CraftingPage.SchematicForm = form
            down.PADRTRIGGER = nil
            button:Hide()
            local padFn = ImprovedForever.Input.Pad
            ImprovedForever.Input.Pad = function() return true end
            watch()
            ImprovedForever.Input.Pad = padFn
            assert(button:IsShown() and anchored == form, "button not at the recipe, with the pad")
            down.PADRTRIGGER = true
            Tap()
            assert(#opened == 2 and opened[2] == 88, "R2 + Cross off the list did not open the shown recipe")
            down.PADRTRIGGER = nil
            Tap()
            assert(#opened == 2, "Cross alone opened the shown recipe")
            panel:Show()
            watch()
            assert(not button:IsShown(), "button up with the panel open")
            panel:Hide()
            watch()
            assert(button:IsShown(), "button not back")
            local inCombat = ImprovedForever.InCombat
            ImprovedForever.InCombat = function() return true end
            watch()
            ImprovedForever.InCombat = inCombat
            assert(not button:IsShown(), "button up in combat")
            watch()
            assert(button:IsShown(), "button not back after combat")
            -- (the recipe page hidden on another tab: no recipe shown)
            window.CraftingPage.IsShown = function() return false end
            watch()
            window.CraftingPage.IsShown = function() return true end
            assert(not button:IsShown(), "button up with the recipe page on another tab")
            shownID = nil
            watch()
            assert(not button:IsShown(), "button up without a recipe")
        end)
        button.SetPoint = setPoint
        TC.Open = open
        for _, n in ipairs(names) do rawset(_G, n, saved[n]) end
        if not ok then error(err, 0) end
    end },
    -- (the profession window's Wiki: LT held + A on a recipe opens what it makes, A alone never, nothing for an enchant)
    { name = "wiki from the profession window", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local LB = IF and IF.Wiki
        if not (LB and IF.Recipes) then return end
        local R, down, opened, makes = IF.Recipes, {}, {}, 2454
        local watch
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            for i = 1, 20 do
                local name = fn and debug.getupvalue(fn, i)
                if not name then break end
                if name == "recipePrompt" then watch = fn end
            end
        end
        assert(watch, "no watch")
        local was = { key = rawget(_G, "IsKeyDown"), open = LB.Open, legend = R.Legend, cursor = R.Cursor,
            read = R.Read, holding = IF.Focus.Holding, combat = IF.InCombat }
        rawset(_G, "IsKeyDown", function(key) return down[key] or false end)
        LB.Open = function(item, origin) opened[#opened + 1] = item .. origin end
        R.Legend = function() return { promptContainerFrame = CreateFrame("Frame") } end
        R.Cursor = function() return makes or 7 end
        R.Read = function() return { output = makes } end
        IF.Focus.Holding, IF.InCombat = function() end, function() return false end
        local function Tap() down.PAD1 = true watch() watch() down.PAD1 = nil watch() end
        local ok, err = pcall(function()
            watch()
            Tap()
            assert(#opened == 0, "A alone opened the Wiki")
            down.PADLTRIGGER = true
            Tap()
            assert(#opened == 1 and opened[1] == "2454ui", "LT + A opened " .. tostring(opened[1]))
            makes = nil
            Tap()
            assert(#opened == 1, "a page for an enchant")
            makes = 2454
            IF.Focus.Holding = function() return true end
            Tap()
            assert(#opened == 1, "opened while a window of ours has the pad")
        end)
        R.Legend = function() end
        watch()
        rawset(_G, "IsKeyDown", was.key)
        LB.Open, R.Legend, R.Cursor, R.Read = was.open, was.legend, was.cursor, was.read
        IF.Focus.Holding, IF.InCombat = was.holding, was.combat
        if not ok then error(err, 0) end
    end },
    { name = "auction filter drawer", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local BY = IF and IF.AuctionBuy
        if not BY then return end
        local s, pad, queries = IF.Auction.Settings(), IF.Input.Pad, 0
        local cats, query, shown = rawget(_G, "AuctionCategories"), BY.Query, BY.window:IsShown()
        rawset(_G, "AuctionCategories", { { name = "Weapons" } })
        BY.Query = function() queries = queries + 1 end
        local ok, err = pcall(function()
            BY.window:Show()
            for _, on in ipairs({ true, false }) do
                IF.Input.Pad = function() return on end
                BY.ResetFilters()
                queries = 0
                BY.ToggleFilters()
                BY.Press("A")
                assert(s.buyUsable and queries == 1, "the first filter not ticked, or the list not asked for at once")
                BY.Render()
                -- (over the list while it is in use, another category picked too)
                local function Chip()
                    for _, f in ipairs(frames) do
                        if f.__text == "Usable" and f:IsVisible() then return true end
                    end
                end
                assert(Chip(), "the filter in use not over the list")
                BY.SetMain(BY.main + 1)
                BY.Render()
                assert(s.buyUsable and Chip(), "another category dropped the filter")
                queries = 1
                BY.Press("DOWN")
                BY.Press("A")
                assert(s.buyMyLevel, "down not to the next filter")
                for _ = 1, 3 do BY.Press("DOWN") end
                BY.Press("A")
                assert(s.buyQualities[1] and not s.buyQualities[0], "a title not skipped")
                BY.Press("X")
                assert(not (s.buyUsable or s.buyMyLevel or next(s.buyQualities)) and queries == 4, "not reset")
                BY.Press("UP") BY.Press("UP") BY.Press("UP") BY.Press("UP")
                BY.Press("B")
                queries = 0
                BY.Press("A")
                assert(queries == 0 and not s.buyUsable, "the drawer closed still has the pad")
            end
        end)
        BY.ResetFilters()
        BY.window:SetShown(shown)
        BY.Query, IF.Input.Pad = query, pad
        rawset(_G, "AuctionCategories", cats)
        if not ok then error(err, 0) end
    end },
    -- (sales counted while a relisted auction passed for sold, and their image: dropped once, prices kept)
    { name = "auction old sales dropped", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local prices, realm = A.Store(), nil
        for _, r in pairs(ImprovedForeverAuctionDB.realms) do
            for _, p in pairs(r.houses or {}) do
                if p == prices then realm = r end
            end
        end
        local day = A.Today() - 1
        prices.sold, prices.watched, prices.items[-7] = { [-7] = { [day] = "60:1920" } }, { [day] = 60 }, { [day] = "2:800" }
        prices.image = { at = 0, owners = {}, items = {} }
        realm.relistRule = nil
        A.Store()
        assert(not (prices.sold or prices.watched or prices.image), "sales of the old rule kept")
        assert(prices.items[-7][day] == "2:800", "a price dropped with them")
        prices.sold = { [-7] = { [day] = "1:900" } }
        A.Store()
        assert(prices.sold, "dropped twice")
        prices.sold, prices.items[-7] = nil, nil
    end },
    -- (what the player has: bags and own auctions, each version apart; bound and sold ones not)
    { name = "auction own units", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local C, AH = C_Container, C_AuctionHouse
        local slots, get, owned = C.GetContainerNumSlots, C.GetContainerItemInfo, rawget(AH, "GetOwnedAuctions")
        local a, b = A.VersionLink(80, "11"), A.VersionLink(80, "22")
        local bag = { { itemID = 80, hyperlink = a }, { itemID = 80, hyperlink = b, isBound = true }, { itemID = 81, stackCount = 5 } }
        C.GetContainerNumSlots = function(i) return i == 0 and 4 or 0 end
        C.GetContainerItemInfo = function(_, slot) return bag[slot] end
        AH.GetOwnedAuctions = function()
            return { { itemKey = { itemID = 80 }, itemLink = b, quantity = 1, status = 0 },
                { itemKey = { itemID = 80 }, itemLink = b, quantity = 1, status = Enum.AuctionStatus.Sold } }
        end
        local ok, mine = pcall(A.Mine)
        C.GetContainerNumSlots, C.GetContainerItemInfo, AH.GetOwnedAuctions = slots, get, owned
        assert(ok, mine)
        assert(mine["80:11"] == 1 and mine["80:22"] == 1 and mine[80] == 2 and mine[81] == 5, "what the player has")
    end },
    -- (gear by its random stats: image, prices, sales and bargains of each version apart)
    { name = "auction gear by version", fn = function()
        local A = rawget(_G, "ImprovedForever") and ImprovedForever.Auction
        if not A then return end
        local AH, CI, S, db = C_AuctionHouse, C_Item, A.Settings(), ImprovedForeverAuctionDB
        local function Link(bonus)
            return "|cff1eff00|Hitem:80::::::::13:1486:::" .. (bonus and "1:" .. bonus or "") .. "::::::|h[x]|h|r"
        end
        assert(A.Version(Link(12754)) == "12754" and A.Version(Link()) == "0" and A.Version(nil) == "?", "a link's version")
        assert(A.Version("|Hitem:80::::::::13:1486:::2:40:41:1:9:5|h") == "40.41", "two bonus IDs")
        assert(A.Version(A.VersionLink(80, "40.41")) == "40.41" and A.Version(A.VersionLink(80, "0")) == "0", "a version's link")
        local names = { "GetNumReplicateItems", "GetReplicateItemInfo", "GetReplicateItemTimeLeft", "GetReplicateItemLink" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(AH, n) end
        local instant, scan, replicateAt, clock, getTime, share = rawget(CI, "GetItemInfoInstant"), S.scan, db.replicateAt,
            time, GetTime, S.bargainShare
        local rows, links = {}, {}
        AH.GetNumReplicateItems = function() return #rows end
        -- (rows: count, buyout, version's bonus (false: none), itemID)
        AH.GetReplicateItemInfo = function(i)
            local r = rows[i + 1]
            return nil, nil, r[1], 2, nil, nil, nil, 0, nil, r[2], nil, nil, nil, nil, nil, nil, r[4] or -80
        end
        AH.GetReplicateItemTimeLeft = function() return 3 end
        AH.GetReplicateItemLink = function(i)
            local bonus = rows[i + 1][3]
            if links[i] then return links[i]() end
            return Link(bonus or nil)
        end
        CI.GetItemInfoInstant = function(id) return id, nil, nil, nil, nil, id == -89 and 7 or 2 end
        local reader
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            for i = 1, 60 do
                local name = fn and debug.getupvalue(fn, i)
                if not name then break end
                if name == "FinishScan" then reader = fn end
            end
        end
        local now, wait = clock(), 0
        GetTime = function() return 5000 + wait end
        time = function() return now end
        local function Scan(list)
            rows, db.replicateAt, now = list, 0, now + 3600
            fire("REPLICATE_ITEM_LIST_UPDATE")
            reader()
        end
        local prices = A.Store()
        prices.image, prices.sold, prices.watched, prices.versions = nil, nil, nil, nil
        S.scan, S.bargainShare = true, 30
        local function Sold(version) return (A.Sold(-80, nil, nil, version)) end
        local ok, err = pcall(function()
            -- (its own lowest each; goods that aren't gear one string)
            Scan({ { 1, 100, 11 }, { 1, 900, 22 }, { 1, 300, 11 }, { 1, 50, 33, -89 } })
            local items = prices.image.items
            assert(items[-80]["11"] == "0,1,0,100,3;0,1,0,300,3" and items[-80]["22"] == "0,1,0,900,3", "the image by version")
            assert(items[-89] == "0,1,0,50,3" and not prices.versions[-89], "no gear, kept by version")
            assert(A.History(-80, 14, nil, "11")[1].lowest == 100 and A.History(-80, 14, nil, "22")[1].lowest == 900
                and A.History(-80)[1].lowest == 100, "each version its lowest")
            -- (gone, the same at another price new: listed again; another version's covers none)
            Scan({ { 1, 95, 11 }, { 1, 300, 11 }, { 1, 800, 11 } })
            assert(Sold("11") == 0 and Sold("22") == 1 and Sold() == 1, "22 sold: " .. Sold("11") .. " " .. Sold("22"))
            assert(A.SoldDays(-80, nil, "22")[A.Today()][2] == 900, "what it sold for")
            -- (two gone, one new: one sold)
            Scan({ { 1, 300, 11 }, { 1, 90, 11 } })
            assert(Sold("11") == 1 and Sold() == 2, "two gone, one new: " .. Sold("11"))
            -- (the time at its lowest price, by its own sales)
            local text = A.SaleText(-80, nil, { price = 90, version = "11",
                listings = { { unit = 80, count = 5, version = "22" }, { unit = 90, count = 1, version = "11" } } })
            assert(text:find("one at the lowest price in ≈ 4 h", 1, true), "its time: " .. text)
            -- (a link not in at first: read again; never: no version, and no sales told of the item)
            links[0] = function() links[0] = nil end
            Scan({ { 1, 90, 11 }, { 1, 300, 11 } })
            assert(A.ScanText() ~= "", "done without the link")
            wait = 3
            reader()
            assert(A.ScanText() == "" and prices.image.items[-80]["11"]:find("0,1,0,90,3", 1, true)
                and not prices.image.items[-80]["?"], "the link read again")
            links[0] = function() end
            Scan({ { 1, 10, 11 } })
            wait = 6
            reader()
            links[0] = nil
            assert(prices.image.items[-80]["?"] and Sold("11") == 1, "an unknown version")
            assert(#A.Bargains() == 0, "an unknown version a bargain")
            -- (a bargain by its own prices: 100 is cheap for 22, not for 11, though 11 is up for less)
            local today = A.Today()
            local function Known(low, sales) return (today - 3) .. ";" .. low .. ";" .. low .. ";" .. low .. ":" .. sales .. ";" .. low end
            prices.versions[-80] = { ["11"] = Known(60, "9:540"), ["22"] = Known(1000, "9:9000"), ["33"] = (today - 1) .. ";900:9:8100" }
            prices.watched = { [today] = 3600 }
            prices.image = { at = 7, owners = {}, items = { [-80] = { ["11"] = "0,1,0,60,3", ["22"] = "0,1,0,100,3;0,1,0,1000,3",
                ["33"] = "0,1,0,50,3" } } }
            local b = A.Bargains()
            assert(#b == 1 and b[1].version == "22" and b[1].minPrice == 100 and b[1].usual == 1000 and b[1].next == 1000,
                "a version by another's price: " .. #b)
            assert(A.BargainLimit(-80, "22") == 700 and not A.BargainLimit(-80, "11") and not A.BargainLimit(-80), "the limit")
            -- (the most gained behind the one surer to sell; an expected loss not shown)
            prices.versions[-80]["11"] = Known(400, "90:36000")
            prices.image = { at = 8, owners = {}, items = { [-80] = { ["11"] = "0,1,0,60,3;0,1,0,400,3",
                ["22"] = "0,1,0,100,3" .. (";0,1,0,1000,3"):rep(900) } } }
            b = A.Bargains()
            assert(#b == 2 and b[1].version == "11" and b[1].gain < b[2].gain and b[1].chance > b[2].chance, "not by the expected")
            prices.watched = { [today] = 10 * 86400 }
            b = A.Bargains()
            prices.image = { at = 9, owners = {}, items = prices.image.items }
            b = A.Bargains()
            assert(#b == 1 and b[1].version == "11", "an expected loss shown")
            -- (days over the last 14 dropped, an item without any gone)
            prices.versions[-80] = { ["11"] = (today - 14) .. ";5;6", ["22"] = (today - 20) .. ";5" }
            prices.versions[-81] = { ["11"] = (today - 20) .. ";5" }
            A.Prune()
            assert(prices.versions[-80]["11"] == (today - 13) .. ";6" and not prices.versions[-80]["22"]
                and not prices.versions[-81], "old days kept")
        end)
        for _, n in ipairs(names) do AH[n] = saved[n] end
        CI.GetItemInfoInstant, S.scan, S.bargainShare, db.replicateAt, time, GetTime = instant, scan, share, replicateAt, clock, getTime
        prices.image, prices.sold, prices.watched, prices.versions, prices.scannedAt = nil, nil, nil, nil, nil
        prices.items[-80], prices.items[-89] = nil, nil
        if not ok then error(err, 0) end
    end },
    -- (the Destroy panel's press unbound: only the press goes, the panel stays on)
    { name = "destroy press unbound", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DS, B = IF and IF.Destroy, IF and IF.Binds
        if not DS then return end
        local def = B.Get("destroy")
        def.set(nil)
        assert(DS.Enabled() and DS.OpenKey() == nil, "unbinding turned the panel off or kept the press")
        def.set("PADLSHOULDER+PADRSTICK")
        assert(DS.OpenKey() == "PADLSHOULDER+PADRSTICK", "a press set")
        assert(not def.accepts("PAD4") and not def.accepts("PADRSTICK") and not def.accepts("PADRTRIGGER+PAD1"),
            "a press the bags use accepted")
        def.set("PAD4")
        assert(DS.OpenKey() == "PADRTRIGGER+PADRSTICK", "a saved press the bags use kept")
        def.reset()
        assert(DS.OpenKey() == "PADRTRIGGER+PADRSTICK", "reset: the default press")
    end },
    -- (the Destroy panel lists all but a quest's, junk first; destroy-all and sell-all take the junk alone, one that
    -- isn't junk needs the long hold)
    { name = "destroy panel: everything listed, only junk in bulk", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local DS, IV = IF and IF.Destroy, IF and IF.ItemValue
        if not DS then return end
        local function item(slot, verdict, tag, value)
            return { bag = 0, slot = slot, itemID = slot, count = 1, quality = 1, value = value, tag = tag,
                verdict = verdict, sellable = value > 0 }
        end
        local bags = { item(1, "keep", "Kept", 0), item(2, "keep", "Quest", 5), item(3, "junk", "Junk", 50),
            item(4, "vendor", "Common", 9), item(5, "junk", "Junk", 20) }
        local saved = { IV.Bags, C_Container.GetContainerItemInfo, IF.DestroyItem, DS.AtVendor, IF.Junk.Sell,
            DS.items, DS.index, GetTime, DS.Destroy }
        local now, gone, one, sold = 100, {}, {}, nil
        local function order()
            local out = {}
            for i, e in ipairs(DS.items) do out[i] = e.slot .. (e.bulk and "b" or "") end
            return table.concat(out, " ")
        end
        local function hold(name, seconds)
            DS.Press(name, true)
            now = now + seconds
            DS.Press(name, false)
        end
        local ok, err = pcall(function()
            IV.Bags = function(filter)
                local out = {}
                for _, e in ipairs(bags) do if filter(e) then out[#out + 1] = e end end
                return out
            end
            C_Container.GetContainerItemInfo = function() return { isLocked = false } end
            IF.DestroyItem = function(_, slot) gone[#gone + 1] = slot return true, false end
            DS.Destroy = function(e) one[#one + 1] = e.slot end
            IF.Junk.Sell = function(list) sold = list end
            _G.GetTime = function() return now end
            DS.AtVendor = function() return false end
            DS.focus = "panel"
            DS.items = DS.Scan()
            assert(order() == "5b 3b 1 4", "the list: " .. order())
            hold("X", 2)
            assert(table.concat(gone, " ") == "5 3", "destroy-all took " .. table.concat(gone, " "))
            DS.index = 1
            hold("A", 0.8)
            DS.index = 3
            hold("A", 0.8)
            assert(table.concat(one, " ") == "5", "a short hold destroyed what isn't junk")
            hold("A", 1.3)
            assert(table.concat(one, " ") == "5 1", "a long hold destroys it")
            DS.AtVendor = function() return true end
            DS.SellAll()
            assert(#sold == 2 and sold[1].slot == 5 and sold[2].slot == 3, "sell-all took more than the junk")
            bags = { bags[1], bags[4] }
            DS.items = DS.Scan()
            assert(order() == "4b 1", "no junk: " .. order())
            bags, gone, DS.AtVendor = { bags[1] }, {}, function() return false end
            DS.items = DS.Scan()
            hold("X", 2)
            assert(#gone == 0 and not DS.holdStart, "nothing for destroy-all, yet it ran")
        end)
        IV.Bags, C_Container.GetContainerItemInfo, IF.DestroyItem, DS.AtVendor, IF.Junk.Sell = unpack(saved, 1, 5)
        DS.items, DS.index, _G.GetTime, DS.Destroy = saved[6], saved[7], saved[8], saved[9]
        if not ok then error(err, 0) end
    end },
    { name = "damage: a session read twice is one fight; a hidden enemy leaves its fields empty", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, meter, store = IF.Damage, C_DamageMeter, IF.charDB.damage
        IF.charDB.damage = nil
        local seconds, damage, enemy = 10, 100, { { sourceCreatureID = 7, name = "Boar", classification = "normal", totalAmount = 5 },
            { sourceCreatureID = 8, name = "Wolf", classification = "elite", totalAmount = 9 } }
        C_DamageMeter = {
            GetAvailableCombatSessions = function() return { { sessionID = 1, durationSeconds = seconds } } end,
            GetCombatSessionSourceFromID = function()
                return { combatSpells = { { spellID = 686, totalAmount = damage, creatureName = "",
                    combatSpellDetails = { unitName = "Wolf", amount = damage } } } }
            end,
            GetCombatSessionFromID = function() return { combatSources = enemy } end,
        }
        local ok, e = pcall(function()
            D.Read()
            seconds, damage = 20, 300
            D.Read()
            local fights = D.Fights()
            assert(#IF.charDB.damage.f == 1 and #fights == 1, "stored twice: " .. #IF.charDB.damage.f)
            local f = fights[1]
            assert(f.d == 300 and f.s == 20 and f.i["686"] == 300, "second values: " .. f.d)
            assert(f.id == 8 and f.name == "Wolf" and f.class == "elite", "the enemy that took most: " .. tostring(f.name))
            -- (a new session, its enemy hidden)
            C_DamageMeter.GetAvailableCombatSessions = function() return { { sessionID = 2, durationSeconds = 8 } } end
            enemy = { { sourceCreatureID = 5, name = 1, totalAmount = 5 } }
            local secret = rawget(_G, "issecretvalue")
            _G.issecretvalue = function(v) return v == 5 or v == 1 end
            local read = pcall(D.Read)
            _G.issecretvalue = secret
            assert(read, "a hidden enemy broke the read")
            fights = D.Fights()
            assert(#fights == 2 and fights[1].id == nil and fights[1].name == "" and fights[1].d == 300,
                "the fight kept without its enemy")
        end)
        -- (its sessions forgotten, for the next check's)
        C_DamageMeter = { GetAvailableCombatSessions = function() return {} end }
        D.Read()
        IF.charDB.damage, C_DamageMeter = store, meter
        assert(ok, e)
    end },
    { name = "damage window: a fight's damage done, damage taken and healing in one view; LB and RB jump between them", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage and IF.Damage.Window and IF.Damage.Open) then return end
        local store, mode, dim, grouping = IF.charDB.damage, IF.db.inputMode, IF.Focus.DimNative, IF.db.damageGroup
        local ok, e = pcall(function()
            IF.db.inputMode, IF.db.damageGroup = "pad", "fight"
            -- (the stub's FrameGlow has no alpha to read: the dimming is not what this checks)
            IF.Focus.DimNative = function() end
            local view, win = IF.Damage.Window, rawget(_G, "ImprovedForeverDamage")
            assert(win, "the damage window is not a global frame")
            assert(view and view.Render, "the damage window's view is missing")
            IF.charDB.damage = { f = {
                "100;5;10;1;Wolf;normal;500;11=500;12@Wolf=30;;",
                "101;5;10;2;Boar;normal;0;;12@Boar=40;;",
                "102;5;10;3;Imp;normal;200;11=200;;;",
                "104;5;10;5;Owl;normal;0;;12@Graufellwölfe=5;;",
                "105;5;10;6;Rat;normal;13;1=1,2=1,3=1,4=1,5=1,6=1,7=1,8=1,9=1,10=1,11=1,12=1,13=1;;;",
            }, s = {} }
            local pad = Up(IF.Damage.Open, "pad", 2)
            assert(pad and pad.catcher, "the window's pad")
            local catcher, sticks = pad.catcher, nil
            catcher.EnableGamePadStick = function(_, on) sticks = on end
            local head, rows, list = Up(view.Render, "head", 3), Up(view.Render, "rows", 3), Up(view.Render, "list", 0)
            assert(head and rows and list, "the window's labels are not reachable")
            local function Press(key) catcher.__scripts.OnGamePadButtonDown(catcher, key) end
            local function Row(i) return DamageRows({ rows[i] }) end
            local function Is(want) assert(DamageRows(rows) == want, "want " .. want .. ", got " .. DamageRows(rows)) end
            view.journey = false
            IF.Damage.Open()
            win.__shown = true
            view:Render()
            assert(view.count == 5, "every fight is listed: " .. tostring(view.count))
            assert(head:GetText():sub(1, 3) == "Rat" and sticks == true, "the newest fight, its rows scroll with the stick")
            view.sel = 2
            view:Render()
            assert(head:GetText():sub(1, 3) == "Owl" and sticks == false, "a fight of four rows leaves the sticks free")
            Is("TAKEN/Taken/a sec./% Total/5/1 Graufellwölfe/5/1/100% 12/5/1/100%")
            assert(rows[1].bar:IsShown() and not rows[2].bar:IsShown() and rows[4].bar:IsShown(), "the head's fill, the spell's bar")
            -- (all three kinds, one below the other; two attackers: the one that did most first; the fight,
            -- without an enemy of its own, named after it)
            local fights = IF.charDB.damage.f
            IF.charDB.damage.f = { "106;5;10;;;;100;11=100;12@Boar=40,12@Wolf=30,13@Wolf=20;21=60,22=20;", "107;5;10;;;;0;;;21=50;" }
            view.sel = 2
            view:Render()
            Is("DONE/Damage/DPS/% Total/100/10 11/100/10/100% TAKEN/Taken/a sec./% Total/90/9 Wolf/50/5/56% 12/30/3/33% 13/20/2/22% "
                .. "Boar/40/4/44% 12/40/4/44% HEALING/Healed/a sec./% Total/80/8 21/60/6/75% 22/20/2/25%")
            assert(list.rows[1].text:GetText() == "Healing only" and list.rows[2].text:GetText() == "Wolf",
                "the fights' names: " .. list.rows[1].text:GetText())
            local rates = DamageRows({ list.rows[2] })
            assert(rates == "10/9/8", "the three rates in the list: " .. rates)
            assert(list.rows[2].bar:IsShown() and not list.rows[1].bar:IsShown(), "no bar for a fight without damage")
            -- (RB and LB jump between the sections, the head of the one in view stays the first row)
            IF.charDB.damage.f = { "108;5;10;1;Rat;normal;10;1=1,2=1,3=1,4=1,5=1,6=1,7=1,8=1,9=1,10=1;"
                .. "1@Rat=1,2@Rat=1,3@Rat=1,4@Rat=1,5@Rat=1,6@Rat=1,7@Rat=1,8@Rat=1;1=1,2=1,3=1,4=1,5=1,6=1,7=1,8=1,9=1,10=1,11=1,12=1;" }
            view.sel, view.top = 1, 3
            view:Render()
            assert(Row(1):sub(1, 4) == "DONE" and rows[2].spell == 10 and view.top == 3, "scrolled: the head stays: " .. Row(1))
            Press("PADRSHOULDER")
            assert(view.top == 13 and Row(1):sub(1, 5) == "TAKEN" and Row(2) == "Total/8/1", "RB: the damage taken: " .. Row(1))
            Press("PADRSHOULDER")
            assert(view.top == 24 and Row(1):sub(1, 7) == "HEALING" and rows[14].spell and not rows[15], "RB: the healing: " .. Row(1))
            Press("PADRSHOULDER")
            assert(view.top == 24, "nothing after the last section")
            Press("PADLSHOULDER")
            assert(view.top == 13, "LB: back")
            IF.charDB.damage.f, view.sel, view.top = fights, 1, 1
            view:Render()
            assert(sticks == true, "the newest fight's spells scroll with the stick")
            Press("PAD4")
            assert(view.journey and sticks == false, "the journey takes no sticks")
            Press("PAD4")
            assert(not view.journey and sticks == true, "back from the journey, the sticks scroll again")
            win.__shown = false
        end)
        IF.charDB.damage, IF.db.inputMode, IF.Focus.DimNative, IF.db.damageGroup = store, mode, dim, grouping
        assert(ok, "damage window check failed: " .. (tostring(e):gsub("loadcheck%.lua", "check file")))
    end },
    { name = "damage groups: the fights by enemy, day, week and level, of one type of enemy", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, store = IF.Damage, IF.charDB.damage
        -- (Sunday 14 June 2026, late; Monday; Tuesday)
        local function At(day, hour) return os.time({ year = 2026, month = 6, day = day, hour = hour }) end
        IF.charDB.damage = { f = {
            At(14, 23) .. ";5;10;1;Wolf;normal;100;11=100;12@Wolf=30;;",
            At(15, 1) .. ";5;10;2;Boar;elite;0;;12@Boar=40;21=5;",
            At(15, 2) .. ";6;30;1;Wolf;normal;900;11=600,13=300;12@Wolf=10,12@Boar=5;;",
            At(16, 2) .. ";6;10;3;Onyx;worldboss;50;11=50;;;",
        }, s = {
            ["5;normal"] = { s = 40, sd = 20, d = 400, n = 3, dt = 60, i = "11=400/20/2", t = "12=60/40/3", ht = 30, h = "21=30/40/3",
                b = "1;5;10;1;Wolf;normal;300;11=300;;;" },
            ["4;elite"] = { s = 10, sd = 10, d = 70, n = 1, dt = 0, i = "11=70/10/1", t = "" },
        } }
        local ok, e = pcall(function()
            local function Said(...)
                local out = {}
                for i, g in ipairs(D.Groups(...)) do out[i] = ("%s:%d:%d:%d"):format(g.label, g.n, g.s, g.d) end
                return table.concat(out, " ")
            end
            local function Is(got, want) assert(got == want, "want " .. want .. ", got " .. got) end
            Is(Said("enemy"), "Onyx:1:10:50 Wolf:2:40:1000 Boar:1:10:0")
            Is(Said("enemy", "boss"), "Onyx:1:10:50")
            Is(Said("enemy", "elite"), "Boar:1:10:0")
            Is(Said("day"), ("%s:1:10:50 %s:2:40:900 %s:1:10:100"):format(date("%d %b", At(16, 12)), date("%d %b", At(15, 12)), date("%d %b", At(14, 12))))
            Is(Said("week"), ("Week of %s:3:50:950 Week of %s:1:10:100"):format(date("%d %b", At(15, 12)), date("%d %b", At(8, 12))))
            Is(Said("fight"), ":4:60:1050")
            -- (the levels take the folded sums in: of their type)
            Is(Said("level"), "Level 6:2:40:950 Level 5:5:60:500 Level 4:1:10:70")
            Is(Said("level", "elite"), "Level 5:1:10:0 Level 4:1:10:70")
            local wolf = D.Groups("enemy")[2]
            assert(wolf.i["11"] == 700 and wolf.i["13"] == 300 and wolf.t.Wolf["12"] == 40 and wolf.t.Boar["12"] == 5
                and wolf.dt == 45 and #wolf.fights == 2 and wolf.fights[1].d == 900 and wolf.best.d == 900, "Wolf's sums")
            local five = D.Groups("level")[2]
            assert(five.i["11"] == 500 and five.t["Older fights"]["12"] == 60 and five.dt == 130 and #five.fights == 2
                and five.best.d == 300, "level 5's sums, the folded ones with them")
            assert(five.h["21"] == 35 and five.ht == 35, "level 5's healing, the folded one with it")
            assert(five.sd == 30 and D.Rate(five) == 500 / 30, "its rate over the seconds of the fights that dealt damage")
            assert(#D.Groups("level")[3].fights == 0, "a level of folded fights has none to open")
        end)
        IF.charDB.damage = store
        D.Fights()
        assert(ok, e)
    end },
    { name = "damage window: D-pad picks the grouping, A opens a group, B goes back, X picks the enemy type", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage and IF.Damage.Window and IF.Damage.Open) then return end
        local store, mode, dim, grouping = IF.charDB.damage, IF.db.inputMode, IF.Focus.DimNative, IF.db.damageGroup
        local view, win = IF.Damage.Window, rawget(_G, "ImprovedForeverDamage")
        local ok, e = pcall(function()
            IF.db.inputMode, IF.db.damageGroup = "pad", nil
            IF.Focus.DimNative = function() end
            IF.charDB.damage = { f = {
                "100;5;10;1;Wolf;normal;500;11=500;12@Wolf=30;;",
                "101;5;10;2;Boar;elite;80;11=80;;;",
                "102;6;30;1;Wolf;normal;100;11=60,13=40;;;",
            }, s = { ["4;normal"] = { s = 10, sd = 10, d = 70, n = 1, dt = 0, i = "11=70/10/1", t = "" } } }
            local catcher = Up(IF.Damage.Open, "pad", 2).catcher
            local head, rows, list = Up(view.Render, "head", 3), Up(view.Render, "rows", 3), Up(view.Render, "list", 3)
            local legend = Up(view.Render, "legend", 0)
            local function Press(key) catcher.__scripts.OnGamePadButtonDown(catcher, key) end
            local function Release(key) catcher.__scripts.OnGamePadButtonUp(catcher, key) end
            local function Row(i) return list.rows[i].text:GetText() .. " " .. DamageRows({ list.rows[i] }) end
            local function Is(want) assert(DamageRows(rows) == want, "want " .. want .. ", got " .. DamageRows(rows)) end
            local function Legend(key)
                for _, def in ipairs(legend.defs) do if def[1] == key then return def[3] end end
            end
            view.journey = false
            IF.Damage.Open()
            win.__shown = true
            view:Render()
            assert(view.count == 2 and Row(1) == "Wolf 15/1/-" and Row(2) == "Boar 8/-/-", "opens by enemy: " .. Row(1) .. " " .. Row(2))
            assert(head:GetText() == "Wolf", "the first group is picked")
            -- (its kinds, then its fights, a star on the best one)
            Is("DONE/Damage/DPS/% Total   best fight 50 DPS/600/15 11/560/14/93% 13/40/1/7% "
                .. "TAKEN/Taken/a sec./% Total/30/1 Wolf/30/1/100% 12/30/1/100% FIGHTS/Done/Taken/Heal/Level "
                .. date("%d %b %H:%M", 102) .. "/3/-/-/6 * " .. date("%d %b %H:%M", 100) .. "/50/3/-/5")
            view.sel = 2
            view:Render()
            assert(DamageRows(rows):find("Total/80/8 ", 1, true), "a single fight has nothing to compare with: " .. DamageRows(rows))
            view.sel = 1
            view:Render()
            Press("PADDDOWN")
            Press("PADDUP")
            assert(Legend("PAD1") == "Open" and Legend("PAD2") == "Close", "the groups' legend")
            Press("PAD1")
            assert(view.count == 2 and view.sel == 1 and Row(2) == "|cffffd100*|r " .. date("%d %b %H:%M", 100) .. " 50/3/-", "Wolf's fights, by their time: " .. Row(2))
            assert(Legend("PAD1") == nil and Legend("PAD2") == "Back", "the opened group's legend")
            Press("PAD1")
            assert(view.count == 2, "a fight has nothing to open")
            -- (no elite Wolf: the group is left)
            Press("PAD3")
            Press("PAD3")
            assert(view.enemyType == "elite" and view.open == nil and view.count == 1 and Row(1) == "Boar 8/-/-", "elite: only the Boar")
            Press("PAD3")
            assert(view.enemyType == "boss" and view.count == 0 and list.rows[1].text:GetText() == "NO SUCH FIGHTS", "no boss")
            Press("PAD1")
            Press("PAD3")
            assert(view.enemyType == nil and view.count == 2, "every type again")
            -- (B: back to the picked group, then the window closes, on the release)
            Press("PADDDOWN")
            Press("PAD1")
            assert(view.open == "Boar", "the Boar's fights")
            Press("PAD2")
            assert(view.open == "Boar", "B waits for its release")
            Release("PAD2")
            assert(view.open == nil and view.sel == 2 and win:IsShown(), "back on the Boar")
            Press("PADDLEFT")
            assert(IF.db.damageGroup == "fight" and view.count == 3, "left from the first grouping: each fight")
            Press("PADDLEFT")
            assert(IF.db.damageGroup == "level" and view.count == 3 and Row(3) == "Level 4 7/-/-", "by level, the folded ones too: " .. Row(3))
            view.sel = 3
            view:Render()
            Press("PAD1")
            assert(view.open == nil and Legend("PAD1") == nil, "a folded level has no fights to open")
            IF.Damage.Open()
            assert(IF.db.damageGroup == "level" and view.sel == 1, "opened again: the grouping is kept")
            Release("PAD2")
            assert(not win.__shown, "B closes the window from the groups")
            -- (level 5 has only folded sums; level 7's fights are each too short to rate)
            IF.charDB.damage = { f = {
                "101;6;10;1;Wolf;normal;100;11=100;12@Wolf=5;;",
                "102;7;3;1;Wolf;normal;30;11=30;;;",
                "103;7;3;1;Wolf;normal;30;11=30;;;",
            }, s = { ["5;normal"] = { s = 40, sd = 20, d = 400, n = 3, dt = 60, i = "11=400/20/2", t = "12=60/40/3" } } }
            IF.Damage.Open()
            win.__shown = true
            view:Render()
            assert(head:GetText() == "Level 7" and Row(1) == "Level 7 10/-/-" and DamageRows(rows):find("Total/60/10 ", 1, true),
                "short fights together have a rate: " .. Row(1) .. " " .. DamageRows(rows))
            Press("PADDDOWN")
            Press("PADDDOWN")
            assert(head:GetText() == "Level 5", "the folded level")
            Is("DONE/Damage/DPS/% Total/400/20 11/400/20/100% TAKEN/Taken/a sec./% Total/60/2 Older fights/60/2/100% 12/60/2/100%")
        end)
        win.__shown = false
        IF.charDB.damage, IF.db.inputMode, IF.Focus.DimNative, IF.db.damageGroup = store, mode, dim, grouping
        view.open, view.enemyType = nil, nil
        assert(ok, "damage groups window check failed: " .. (tostring(e):gsub("loadcheck%.lua", "check file")))
    end },
    { name = "damage: the damage taken lands per attacker and spell; a taken-only fight is stored and leaves the journey alone", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, meter, store, types = IF.Damage, C_DamageMeter, IF.charDB.damage, rawget(Enum, "DamageMeterType")
        IF.charDB.damage = nil
        Enum.DamageMeterType = { DamageDone = 0, DamageTaken = 7, EnemyDamageTaken = 10 }
        local seconds, own, taken = 10, { { spellID = 686, totalAmount = 100, creatureName = "" } }, nil
        local function Hit(name, amount) return { unitName = name, amount = amount } end
        taken = {
            -- (Wolf twice for the same spell: added)
            { spellID = 100, creatureName = "", totalAmount = 30, combatSpellDetails = Hit("Wolf", 30) },
            { spellID = 100, creatureName = "", totalAmount = 10, combatSpellDetails = Hit("Boar", 10) },
            { spellID = 100, creatureName = "", totalAmount = 5, combatSpellDetails = Hit("Wolf", 5) },
            -- (a companion's spell; names stripped of what the string uses)
            { spellID = 200, creatureName = "Imp;,", totalAmount = 7, combatSpellDetails = Hit("Wolf", 7) },
            { spellID = 200, creatureName = "Imp;,", totalAmount = 3, combatSpellDetails = Hit("Bo=ar@", 3) },
            -- (the total counts, not the detail's amount)
            { spellID = 300, creatureName = "", totalAmount = 295, combatSpellDetails = Hit("Wolf", 148) },
        }
        C_DamageMeter = {
            GetAvailableCombatSessions = function() return { { sessionID = 1, durationSeconds = seconds } } end,
            GetCombatSessionSourceFromID = function(_, kind)
                if kind == Enum.DamageMeterType.DamageTaken then return { combatSpells = taken } end
                return { combatSpells = own }
            end,
            GetCombatSessionFromID = function()
                return { combatSources = { { sourceCreatureID = 8, name = "Wolf", classification = "normal", totalAmount = 9 } } }
            end,
        }
        local ok, e = pcall(function()
            D.Read()
            local f = D.Fights()[1]
            assert(f.d == 100 and f.dt == 350, "the sum taken: " .. tostring(f.dt))
            assert(f.t.Wolf and f.t.Wolf["100"] == 35 and f.t.Wolf["200:Imp"] == 7 and f.t.Wolf["300"] == 295, "Wolf's spells")
            local attackers = 0
            for _ in pairs(f.t) do attackers = attackers + 1 end
            assert(f.t.Boar and f.t.Boar["100"] == 10 and f.t.Boar["200:Imp"] == 3 and attackers == 2,
                "Boar's spells, and no other attacker")
            local journey, best = D.Journey(), D.Best(8)
            assert(next(journey) and best and best.d == 100, "an own fight to compare against")
            -- (a session with only damage taken: stored, the own figures unchanged)
            own = {}
            C_DamageMeter.GetAvailableCombatSessions = function() return { { sessionID = 2, durationSeconds = 10 } } end
            D.Read()
            local fights = D.Fights()
            assert(#fights == 2 and fights[1].d == 0 and fights[1].dt == 350, "a taken-only fight stored: " .. #fights)
            local after = D.Journey()
            for level, rates in pairs(journey) do assert(after[level].d == rates.d, "the journey at level " .. level) end
            assert(D.Best(8) == best or D.Best(8).line == best.line, "Best moved by a taken-only fight")
            assert(D.Rate(fights[1]) == nil, "a rate for a fight that dealt nothing")
            -- (past 30 days both fold: their damage taken stays in the sums)
            local taken = 0
            for _, f in ipairs(D.Fights()) do taken = taken + f.dt end
            D.Compact(time() + 100 * 86400)
            local folded = 0
            for _, sum in pairs(IF.charDB.damage.s) do folded = folded + sum.dt end
            assert(#D.Fights() == 0 and taken > 0 and folded == taken, "the damage taken folded: " .. folded)
            -- (an older string without the field, and the new one, read back)
            local old = D.Parse("100;5;10;1;Wolf;normal;500;11=500")
            assert(old.d == 500 and old.i["11"] == 500 and next(old.t) == nil and old.dt == 0, "an old fight string")
            local new = D.Parse("100;5;10;1;Wolf;normal;500;11=500;12@Wolf=30,13:Imp@Boar=5")
            assert(new.i["11"] == 500 and new.i["12"] == nil and new.t.Wolf["12"] == 30 and new.t.Boar["13:Imp"] == 5
                and new.dt == 35, "a new fight string")
        end)
        -- (a hidden amount in the taken part: the fight is kept with its own damage, without the part)
        IF.charDB.damage = nil
        own = { { spellID = 686, totalAmount = 100, creatureName = "" } }
        local secret = rawget(_G, "issecretvalue")
        local kept = {}
        for _, case in ipairs({ { id = 3, name = "Wolf", amount = 31 }, { id = 4, name = "Hidden", amount = 4 } }) do
            taken = { { spellID = 100, creatureName = "", totalAmount = case.amount, combatSpellDetails = Hit(case.name, case.amount) } }
            C_DamageMeter.GetAvailableCombatSessions = function() return { { sessionID = case.id, durationSeconds = 10 } } end
            _G.issecretvalue = function(v) return v == 31 or v == "Hidden" end
            local read = pcall(D.Read)
            _G.issecretvalue = secret
            kept[#kept + 1] = read and D.Fights()[1]
        end
        C_DamageMeter = { GetAvailableCombatSessions = function() return {} end }
        D.Read()
        IF.charDB.damage, C_DamageMeter, Enum.DamageMeterType = store, meter, types
        assert(ok, e)
        for _, f in ipairs(kept) do
            assert(f and f.d == 100 and f.dt == 0 and next(f.t) == nil and f.line:sub(-1) == ";",
                "a hidden taken amount or name dropped the fight or kept the part")
        end
    end },
    { name = "damage: healing per spell with a shield once, the own damage per enemy of the player alone; a healing-only fight is kept, a hidden amount leaves only the healing", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, meter, store, types = IF.Damage, C_DamageMeter, IF.charDB.damage, rawget(Enum, "DamageMeterType")
        IF.charDB.damage = nil
        Enum.DamageMeterType = { DamageDone = 0, DamageTaken = 7, HealingDone = 2, Absorbs = 4, EnemyDamageTaken = 10 }
        local seconds, own, heal, absorb, enemy, fromEnemy = 10, { { spellID = 686, totalAmount = 100, creatureName = "" } }, {}, {}, {}, {}
        local function Spell(id, amount) return { spellID = id, totalAmount = amount, creatureName = "" } end
        local function Hit(attacker, amount)
            return { spellID = 100, creatureName = "", totalAmount = amount, combatSpellDetails = { unitName = attacker, amount = amount } }
        end
        C_DamageMeter = {
            GetAvailableCombatSessions = function() return { { sessionID = 1, durationSeconds = seconds } } end,
            GetCombatSessionSourceFromID = function(_, kind, guid)
                if kind == Enum.DamageMeterType.HealingDone then return { combatSpells = heal } end
                if kind == Enum.DamageMeterType.Absorbs then return { combatSpells = absorb } end
                if kind == Enum.DamageMeterType.DamageDone then return { combatSpells = own } end
                if kind == Enum.DamageMeterType.EnemyDamageTaken then return { combatSpells = fromEnemy[guid] or {} } end
                return { combatSpells = {} }
            end,
            GetCombatSessionFromID = function(_, kind)
                if kind == Enum.DamageMeterType.DamageDone then
                    return { combatSources = { { name = "Priest", isLocalPlayer = true }, { name = "Tank" } } }
                end
                return { combatSources = enemy }
            end,
        }
        enemy = {
            { name = "Boar", sourceGUID = "boar1", sourceCreatureID = 7, totalAmount = 540 },
            { name = "Boar", sourceGUID = "boar2", sourceCreatureID = 7, totalAmount = 20 },
            { name = "Wolf", sourceGUID = "wolf", sourceCreatureID = 8, totalAmount = 9 },
        }
        -- (a group member's damage to the same boar is not the player's)
        fromEnemy = {
            boar1 = { Hit("Priest", 40), Hit("Tank", 500) },
            boar2 = { Hit("Priest", 20) },
            wolf = { Hit("Priest", 9) },
        }
        local ok, e = pcall(function()
            -- (the shield 3 is in HealingDone too: counted once, with the healing's amount)
            heal, absorb = { Spell(1, 50), Spell(2, 30), Spell(3, 10) }, { Spell(3, 20), Spell(4, 5) }
            D.Read()
            local f = D.Fights()[1]
            assert(f.h["1"] == 50 and f.h["2"] == 30 and f.h["3"] == 10 and f.h["4"] == 5 and f.ht == 95,
                "healing per spell: " .. tostring(f.ht))
            assert(f.e.Boar == 60 and f.e.Wolf == 9, "own damage per enemy: " .. tostring(f.e.Boar))
            assert(select(2, IF.charDB.damage.f[1]:gsub(";", "")) == 10, "the fight string's fields")
            -- (a session with healing only: stored)
            own, heal, absorb, enemy = {}, { Spell(1, 40) }, {}, {}
            C_DamageMeter.GetAvailableCombatSessions = function() return { { sessionID = 2, durationSeconds = 10 } } end
            D.Read()
            local fights = D.Fights()
            assert(#fights == 2 and fights[1].d == 0 and fights[1].ht == 40, "a healing-only fight: " .. #fights)
            -- (a hidden amount in the healing: the fight is kept with its damage, without the healing)
            own, heal = { Spell(686, 100) }, { Spell(5, 77) }
            C_DamageMeter.GetAvailableCombatSessions = function() return { { sessionID = 3, durationSeconds = 10 } } end
            local secret = rawget(_G, "issecretvalue")
            _G.issecretvalue = function(v) return v == 77 end
            local read = pcall(D.Read)
            _G.issecretvalue = secret
            assert(read, "a hidden healing amount broke the read")
            fights = D.Fights()
            assert(#fights == 3 and fights[1].d == 100 and fights[1].ht == 0 and next(fights[1].h) == nil,
                "the fight kept without its healing")
            -- (past 30 days the fights fold with their healing)
            D.Compact(time() + 100 * 86400)
            local healed = 0
            for _, sum in pairs(IF.charDB.damage.s) do healed = healed + sum.ht end
            assert(#IF.charDB.damage.f == 0 and healed == 135, "the healing folded: " .. healed)
            -- (fight strings: 8 and 9 fields as before, 11 with the healing and the targets)
            local old = D.Parse("100;5;10;1;Wolf;normal;500;11=500")
            assert(old.d == 500 and old.ht == 0 and next(old.e) == nil, "an 8-field fight string")
            local nine = D.Parse("100;5;10;1;Wolf;normal;500;11=500;12@Wolf=30")
            assert(nine.dt == 30 and nine.ht == 0 and next(nine.e) == nil, "a 9-field fight string")
            local new = D.Parse("100;5;10;1;Wolf;normal;500;11=500;12@Wolf=30;13=40,14=5;Boar=60")
            assert(new.ht == 45 and new.h["13"] == 40 and new.e.Boar == 60 and new.dt == 30, "an 11-field fight string")
        end)
        -- (its sessions forgotten, for the next check's)
        C_DamageMeter = { GetAvailableCombatSessions = function() return {} end }
        D.Read()
        IF.charDB.damage, C_DamageMeter, Enum.DamageMeterType = store, meter, types
        assert(ok, e)
    end },
    { name = "damage: old fights fold into their level and enemy class, the best stays, the journey and Best hold", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, store = IF.Damage, IF.charDB.damage
        local DAY, NOW = 86400, 100 * 86400
        local function Fight(age, level, s, d, id, spell)
            return ("%d;%d;%d;%d;Wolf;normal;%d;%d=%d"):format(NOW - age * DAY, level, s, id, d, spell, d)
        end
        IF.charDB.damage = { f = {
            Fight(40, 5, 10, 100, 1, 11),     -- (old, 10 a second)
            Fight(41, 5, 4, 400, 1, 11),      -- (old, under 5 s: never the best)
            Fight(42, 5, 10, 50, 1, 12),      -- (old, worse than the first)
            Fight(2, 5, 10, 200, 1, 11),      -- (recent)
            Fight(1, 6, 10, 90, 2, 11),
        }, s = {} }
        local ok, e = pcall(function()
            local before = D.Journey()
            D.Compact(NOW)
            local db = IF.charDB.damage
            local sum = db.s["5;normal"]
            assert(#db.f == 2, "recent fights kept: " .. #db.f)
            assert(sum and sum.s == 24 and sum.d == 550 and sum.n == 3, "the sum: " .. tostring(sum and sum.d))
            local spells = D.Unpack(sum.i)
            assert(spells["11"].d == 500 and spells["12"].d == 50 and spells["12"].n == 1, "its spells")
            assert(sum.b == Fight(40, 5, 10, 100, 1, 11), "the best stayed: " .. tostring(sum.b))
            local after = D.Journey()
            for level, rates in pairs(before) do assert(after[level].d == rates.d, "the journey at level " .. level) end
            assert(after[5] and after[6] and not after[7], "a value for each level with fights")
            -- (a folded fight better than b replaces it)
            D.Compact(NOW + 100 * DAY)
            assert(IF.charDB.damage.s["5;normal"].b == Fight(2, 5, 10, 200, 1, 11), "a better fight became the best")
            local best = D.Best(1)
            assert(best and best.d == 200, "Best among folded bests")
            assert(D.Best(2).d == 90 and not D.Best(3), "Best of each enemy")
        end)
        IF.charDB.damage = store
        D.Fights()
        assert(ok, e)
    end },
    { name = "damage: a folded fight keeps its damage taken and healing in full, and every name", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, store = IF.Damage, IF.charDB.damage
        local DAY, NOW = 86400, 100 * 86400
        local taken = {}
        for n = 1, 12 do taken[#taken + 1] = ("12@Atk%02d=%d"):format(n, n) end
        IF.charDB.damage = { f = {
            ("%d;5;10;1;Wolf;normal;100;11=100;%s;20=40,21=5;Hero=60,Pet=40"):format(NOW - 40 * DAY, table.concat(taken, ",")),
            ("%d;5;30;1;Wolf;normal;0;;;20=50;"):format(NOW - 40 * DAY),
        }, s = {} }
        local ok, e = pcall(function()
            D.Compact(NOW)
            local sum = IF.charDB.damage.s["5;normal"]
            assert(#IF.charDB.damage.f == 0 and sum, "the fights folded")
            assert(sum.d == 100 and sum.dt == 78 and sum.ht == 95 and sum.s == 40 and sum.sd == 10,
                "the sums keep their full amounts, the seconds of the fights that dealt damage apart")
            local a, t, h, e = D.Unpack(sum.a), D.Unpack(sum.t), D.Unpack(sum.h), D.Unpack(sum.e)
            local names = 0
            for _ in pairs(a) do names = names + 1 end
            assert(names == 12, "every attacker kept: " .. names)
            assert(a.Atk12.d == 12 and a.Atk03.s == 10 and a.Atk03.n == 1, "an attacker's damage, seconds and fights")
            assert(t["12"].d == 78 and t["12"].n == 1, "damage taken per spell")
            assert(h["20"].d == 90 and h["20"].n == 2 and h["21"].d == 5, "healing per spell")
            assert(e.Hero.d == 60 and e.Pet.d == 40, "damage per enemy name")
            local rates = D.Journey()[5]
            assert(rates.d == 10 and rates.t == 78 / 40 and rates.h == 95 / 40,
                "the journey: damage over the seconds that dealt, taken and healing over all")
            -- (a later fold adds to the packed lists; the weakest attacker, one fight at a time, passes the others)
            for n = 1, 3 do
                IF.charDB.damage.f = { ("%d;5;2.5;1;Wolf;normal;0;;12@Atk01=9;;"):format(NOW - 40 * DAY) }
                D.Compact(NOW)
            end
            local first = D.Totals(NOW, math.huge, "taken", "sum").names[1]
            assert(first.key == "Atk01" and first.d == 28 and first.n == 4 and first.rate == 28 / 17.5,
                "the attacker grown over several folds: " .. first.key .. " " .. first.d)
            -- (an older sum, its damage per spell a plain table, is read and folded into)
            IF.charDB.damage = { f = { ("%d;5;10;1;Wolf;normal;100;11=100"):format(NOW - 40 * DAY) },
                s = { ["5;normal"] = { s = 20, d = 200, n = 2, i = { ["11"] = 200 } } } }
            assert(D.Totals(NOW, math.huge, "done", "sum").spells[1].d == 300, "an older sum read")
            D.Compact(NOW)
            assert(D.Unpack(IF.charDB.damage.s["5;normal"].i)["11"].d == 300, "an older sum folded into")
        end)
        IF.charDB.damage = store
        D.Fights()
        assert(ok, e)
    end },
    { name = "damage totals: a week's sums are the fights' sums, both sorts agree, a rate is over its spell's own fights", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, store = IF.Damage, IF.charDB.damage
        local DAY, NOW = 86400, 100 * 86400
        local function Find(list, key)
            for _, e in ipairs(list) do if e.key == key then return e end end
        end
        IF.charDB.damage = { f = {
            ("%d;5;10;1;Wolf;normal;100;11=60,12=40;;20=30;Hero=70,Pet=30"):format(NOW - DAY),
            ("%d;5;20;1;Wolf;normal;200;11=150,13=50;12@Atk=30,13@Atk2=10;20=10,21=5;Hero=200"):format(NOW - 2 * DAY),
            ("%d;5;8;1;Wolf;normal;80;11=80;;;Hero=80"):format(NOW - 10 * DAY),
        }, s = {} }
        local ok, e = pcall(function()
            local total = 0
            for _, f in ipairs(D.Fights()) do if f.time >= NOW - 7 * DAY then total = total + f.d end end
            assert(total == 300, "the fights of the week: " .. total)
            local done = D.Totals(NOW, 7, "done", "sum")
            local spellSum, nameSum = 0, 0
            for _, s in ipairs(done.spells) do spellSum = spellSum + s.d end
            for _, s in ipairs(done.names) do nameSum = nameSum + s.d end
            assert(spellSum == total and nameSum == total, "the sums: " .. spellSum .. " " .. nameSum)
            local s11 = Find(done.spells, "11")
            assert(s11.d == 210 and s11.n == 2 and s11.rate == 7, "spell 11 over its two fights")
            assert(Find(done.spells, "13").rate == 2.5 and Find(done.names, "Hero").d == 270, "spell 13, name Hero")
            assert(Find(done.names, "Pet").rate == 3, "name Pet over its one fight")
            local bySum, byRate = {}, {}
            for i, s in ipairs(done.spells) do bySum[i] = s.key end
            for i, s in ipairs(D.Totals(NOW, 7, "done", "rate").spells) do byRate[i] = s.key end
            assert(table.concat(bySum, " ") == "11 13 12", "by sum: " .. table.concat(bySum, " "))
            assert(table.concat(byRate, " ") == "11 12 13", "by rate: " .. table.concat(byRate, " "))
            local taken = D.Totals(NOW, 7, "taken", "sum")
            assert(Find(taken.spells, "12").d == 30 and Find(taken.spells, "12").rate == 1.5, "taken per spell")
            assert(Find(taken.names, "Atk2").d == 10 and Find(taken.names, "Atk2").rate == 0.5, "taken per attacker")
            local heal = D.Totals(NOW, 7, "healing", "sum")
            assert(heal.names == nil, "healing has no names")
            assert(Find(heal.spells, "20").d == 40 and Find(heal.spells, "20").rate == 40 / 30, "healing per spell")
        end)
        IF.charDB.damage = store
        D.Fights()
        assert(ok, e)
    end },
    { name = "damage totals: all of the time takes the folded sums in, a week does not", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Damage) then return end
        local D, store = IF.Damage, IF.charDB.damage
        local DAY, NOW = 86400, 100 * 86400
        local function Find(list, key)
            for _, e in ipairs(list) do if e.key == key then return e end end
        end
        IF.charDB.damage = { f = {
            ("%d;5;10;1;Wolf;normal;100;11=100;;;Hero=100"):format(NOW - DAY),
            ("%d;5;10;1;Wolf;normal;50;11=50;;;Hero=50"):format(NOW - 40 * DAY),
        }, s = {} }
        local ok, e = pcall(function()
            D.Compact(NOW)
            assert(#IF.charDB.damage.f == 1 and IF.charDB.damage.s["5;normal"], "the old fight folded")
            local week = Find(D.Totals(NOW, 7, "done", "sum").spells, "11")
            assert(week.d == 100 and week.n == 1, "a week has no folded fight: " .. week.d)
            local all = Find(D.Totals(NOW, math.huge, "done", "sum").spells, "11")
            assert(all.d == 150 and all.n == 2 and all.rate == 7.5, "all: the folded fight counts: " .. all.d)
        end)
        IF.charDB.damage = store
        D.Fights()
        assert(ok, e)
    end },
    -- (S-365: without the pad the window's own buttons show with the mouse; with the pad they follow its focus)
    { name = "finances: buttons with the mouse, the pad's with its focus", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Finances and IF.Finances.Window) then return end
        local view, win = IF.Finances.Window, rawget(_G, "ImprovedForeverFinances")
        local padWas, shownWas, detailWas, focusWas = IF.Input.Pad, win.__shown, view.detail, view.focus
        local modeWas, allWas = view.mode, view.all
        local ok, e = pcall(function()
            local legend = Up(view.Render, "legend", 0)
            local function Legend(key)
                for _, def in ipairs(legend.defs or {}) do if def[1] == key then return def[3] end end
            end
            local function check(ok2, msg) if not ok2 then error(msg, 0) end end
            win.__shown = true
            view.detail = nil
            IF.Input.Pad = function() return false end
            view.focus = "window"
            view:Render()
            check(Legend("PAD4") == "Filter" and Legend("PAD3") and Legend("PAD1") == "Bookings"
                and Legend("PAD2") == "Close", "no mouse buttons with the pad off")
            check(legend.row:IsShown(), "the mouse buttons are not shown")
            -- (a click: the button's mouse down and up, as the game sends them)
            local function Click(label)
                for _, ps in pairs(Up(legend.Set, "mouseBuilt", 0)) do
                    for _, p in ipairs(ps) do
                        if p:IsShown() and p.__text == label then
                            p.__scripts.OnMouseDown(p, "LeftButton")
                            p.__scripts.OnMouseUp(p, "LeftButton")
                            return
                        end
                    end
                end
                error("no mouse button " .. label, 0)
            end
            local mode, all = view.mode, view.all
            Click("Filter")
            check(view.mode ~= mode, "Filter by mouse does nothing")
            Click(view.all and "This character" or "All characters")
            check(view.all ~= all, "the characters switch by mouse does nothing")
            view.detail = "x"
            view:Render()
            Click("Back")
            check(view.detail == nil, "Back by mouse does nothing")
            IF.Input.Pad = function() return true end
            view:Render()
            check(not legend:IsShown(), "the legend shows with the pad on the game's window")
            view.focus = "ours"
            view:Render()
            check(Legend("PAD4") == "Filter" and Legend("PAD2") == "Close", "the pad's legend lost")
            IF.Input.Pad = function() return false end
            view.focus = "window"
            view:Render()
            Click("Close")
            check(not win:IsShown(), "Close by mouse does nothing")
        end)
        IF.Input.Pad, win.__shown, view.detail, view.focus = padWas, shownWas, detailWas, focusWas
        view.mode, view.all = modeWas, allWas
        if not ok then error(e, 0) end
    end },
    -- (S-365: the Diary's Close shows with the mouse too, and with the pad only while it has the pad)
    { name = "diary: close with the mouse, the pad's with its focus", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Diary and IF.Diary.Window) then return end
        local view, win = IF.Diary.Window, rawget(_G, "ImprovedForeverDiary")
        local padWas = IF.Input.Pad
        local ok, e = pcall(function()
            local legend = Up(view.Render, "legend", 0)
            local function Legend(key)
                for _, def in ipairs(legend.defs or {}) do if def[1] == key then return def[3] end end
            end
            local function check(ok2, msg) if not ok2 then error(msg, 0) end end
            IF.Input.Pad = function() return false end
            IF.Diary.Open()
            view.focus = "window"
            view:Render()
            check(Legend("PAD2") == "Close", "no Close with the mouse")
            check(legend.row:IsShown(), "the mouse's Close is not shown")
            -- (a click: the button's mouse down and up, as the game sends them)
            local function Click(label)
                for _, ps in pairs(Up(legend.Set, "mouseBuilt", 0)) do
                    for _, p in ipairs(ps) do
                        if p:IsShown() and p.__text == label then
                            p.__scripts.OnMouseDown(p, "LeftButton")
                            p.__scripts.OnMouseUp(p, "LeftButton")
                            return
                        end
                    end
                end
                error("no mouse button " .. label, 0)
            end
            IF.Input.Pad = function() return true end
            view:Render()
            check(not legend:IsShown(), "the legend shows with the pad on the game's window")
            view.focus = "ours"
            view:Render()
            check(Legend("PAD2") == "Close", "the pad's Close lost")
            IF.Input.Pad = function() return false end
            view.focus = "window"
            view:Render()
            Click("Close")
            check(not win:IsShown(), "Close by mouse does nothing")
        end)
        IF.Input.Pad = padWas
        win:Hide()
        if not ok then error(e, 0) end
    end },
    -- (S-233: the ledger's bookings of two characters over days, one compacted, read by Finances)
    { name = "finances: head, sources and bookings equal the ledger", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Finances and IF.Ledger) then return end
        local F, L, V = IF.Finances, IF.Ledger, IF.Finances.Window
        local wasTime, wasName, wasLedger, wasMoney = time, UnitName, IF.db.ledger, rawget(_G, "GetMoneyString")
        IF.db.ledger = nil
        _G.GetMoneyString = function(c) return tostring(c) end
        local ok, e = pcall(function()
            local DAY, b = 86400, os.time({ year = 2026, month = 6, day = 10, hour = 12 })
            local now, who = b, "Anna"
            time = function(t) if t then return os.time(t) end return now end
            UnitName = function() return who end
            local function Book(at, name, ...) now, who = at, name; L.Book(...) end
            -- (old: compacted into day sums)
            Book(b, "Anna", "ahsale", 1000, 5, 2, "A")
            Book(b, "Anna", "ahcut", -50, 5, 2, "A")
            Book(b, "Bob", "sell", 70, 6, 1)
            local today = b + 119 * DAY
            Book(today - 3 * DAY, "Bob", "quest", 200)
            Book(today - 3 * DAY + 5, "Bob", "transfer", 100)
            Book(today - DAY, "Anna", "auction", 40)
            Book(today, "Anna", "coin", 30, 100)
            Book(today, "Anna", "repair", -20)
            Book(today, "Anna", "ahsale", 500, 5, 1, "A")
            Book(today + 5, "Anna", "ahexpired", 0, 5, 3, "A")
            Book(today + 10, "Anna", "transfer", -100)
            -- (on the period's edges: the first instant of the 7 days is in, the end is out)
            local from7, to7 = F.Range(7, today)
            assert(from7 == F.Midnight(today) - 6 * DAY, "7 days begin six days back")
            Book(from7, "Anna", "buy", -10, 9, 1)
            Book(to7, "Anna", "buy", -3, 9, 1)
            now = today + 20
            L.Compact(b + 120 * DAY)
            assert(#IF.db.ledger.d == 3 and #IF.db.ledger.e == 10, "compaction moved " .. #IF.db.ledger.d)
            now = today + 20
            local function Strip(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
            local function GroupOf(src) return (src == "auction" or src:sub(1, 2) == "ah") and "auction" or src end
            local function Signed(n) return n == 0 and "-" or (n > 0 and "+" or "-") .. math.abs(n) end

            -- (the head and the source list, one character and all, equal the ledger's sums)
            for _, period in ipairs({ 1, 2, 3 }) do
                for _, all in ipairs({ false, true }) do
                    local days = ({ 7, 30, false })[period]
                    local from, to = F.Range(days, now)
                    local filter = { char = not all and "Realm-Anna" or nil }
                    local data = F.Data(days, all, now)
                    local whole = (L.Sum(from, to, filter).all or { amount = 0 }).amount
                    assert(data.net == whole and data.earned + data.spent == whole,
                        ("head %s/%s: net %d earned %d spent %d, ledger %d"):format(tostring(days), tostring(all),
                            data.net, data.earned, data.spent, whole))
                    local want = {}
                    for src, g in pairs(L.Sum(from, to, filter, "src")) do
                        want[GroupOf(src)] = (want[GroupOf(src)] or 0) + g.amount
                    end
                    local seen = 0
                    for _, row in ipairs(data.sources) do
                        seen = seen + 1
                        assert(want[row.key] == row.net and row.earned + row.spent == row.net,
                            ("source %s (%s/%s): %s, ledger %s"):format(row.key, tostring(days), tostring(all), row.net,
                                tostring(want[row.key])))
                    end
                    for _ in pairs(want) do seen = seen - 1 end
                    assert(seen == 0, "a source missing or too many")
                    -- (the window shows the same)
                    V.mode, V.period, V.all, V.sel, V.top, V.detail = 1, period, all, 1, 1, nil
                    IF.Finances.Open()
                    local texts = {}
                    for _, p in ipairs(V.sums) do if p:IsShown() then texts[#texts + 1] = Strip(p.value:GetText()) end end
                    assert(table.concat(texts, " ") == Signed(data.earned) .. " " .. Signed(data.spent) .. " " .. Signed(data.net),
                        "head shows " .. table.concat(texts, " "))
                    for i, row in ipairs(F.Rows(data, "all")) do
                        if i <= #V.rows then
                            assert(V.rows[i]:IsShown() and Strip(V.rows[i].cols[4]:GetText()) == Signed(row.net),
                                "row " .. i .. " shows " .. tostring(V.rows[i].cols[4]:GetText()))
                        end
                    end
                end
            end
            -- (the groups and their sums, all time, all characters, by hand)
            local data = F.Data(false, true, now)
            local by = {}
            for _, r in ipairs(data.sources) do by[r.key] = r end
            assert(by.auction and by.auction.net == 1490 and by.auction.earned == 1540 and by.auction.spent == -50,
                "the auction group: " .. tostring(by.auction and by.auction.net))
            assert(not by.ahsale and not by.ahcut, "an auction code listed by itself")
            assert(by.transfer.net == 0 and by.transfer.earned == 100 and by.transfer.spent == -100, "the transfer pair")
            -- (the sort: the biggest net first, the earned filter only what earned, the spent filter only what spent)
            local rows = F.Rows(data, "all")
            for i = 2, #rows do assert(math.abs(rows[i - 1].net) >= math.abs(rows[i].net), "sorted by net") end
            for _, r in ipairs(F.Rows(data, "earned")) do assert(r.earned > 0, "earned rows") end
            for _, r in ipairs(F.Rows(data, "spent")) do assert(r.spent < 0, "spent rows") end
            assert(#F.Rows(data, "spent") == 4 and F.Rows(data, "spent")[1].key == "transfer", "spent rows: " .. #F.Rows(data, "spent"))

            -- (A on a source lists exactly its bookings in the period)
            local function Amounts(list)
                local out = {}
                for _, x in ipairs(list) do out[#out + 1] = x.src .. "=" .. x.amount .. (x.day and "d" or "") end
                return table.concat(out, " ")
            end
            local codes = { auction = true, ahsale = true, ahcut = true, ahexpired = true }
            local from, to = F.Range(false, now)
            assert(next(L.Entries(from, to, { srcs = codes })) and L.Entries(from, to, { srcs = codes })[1].seq == nil, "no seq on entries")
            local all = F.Bookings(false, true, "auction", "all", now)
            assert(Amounts(all) == Amounts(L.Entries(from, to, { srcs = codes })), "bookings: " .. Amounts(all))
            assert(#all == 5 and Amounts(all):find("ahsale=1000d", 1, true) and Amounts(all):find("ahcut=-50d", 1, true),
                "the compacted days came as day entries: " .. Amounts(all))
            for _, x in ipairs(all) do assert(F.Group(x.src) == "auction", "another source: " .. x.src) end
            local month = F.Bookings(30, true, "auction", "all", now)
            assert(#month == 3, "30 days leave the old ones out: " .. Amounts(month))
            assert(#F.Bookings(30, false, "auction", "earned", now) == 2 and #F.Bookings(30, false, "auction", "spent", now) == 0,
                "this character's earned side")
            -- (the window: A opens it, B goes back)
            V.mode, V.period, V.all, V.sel, V.top, V.detail = 1, 3, true, 1, 1, nil
            F.Open()
            for i, r in ipairs(F.Rows(F.Data(false, true, now), "all")) do if r.key == "auction" then V.sel = i end end
            V.Press("A", true)
            assert(V.detail == "auction" and V.rows[5]:IsShown() and not V.rows[6]:IsShown(), "A listed " .. tostring(V.detail))
            assert(Strip(V.rows[1].cols[1]:GetText()):find("^ahexpired") and Strip(V.rows[2].cols[4]:GetText()) == "+500",
                "newest first: " .. V.rows[1].cols[1]:GetText())
            V.Press("B", false)
            assert(not V.detail and V.list:IsShown(), "B went back")

            -- (a booking on the end instant is not in; the one on the first instant is)
            assert(#L.Entries(from7, to7, { src = "buy" }) == 1 and #L.Entries(to7, to7 + 1, { src = "buy" }) == 1
                and L.Entries(from7 - 1, from7, { src = "buy" })[1] == nil, "the period's edges")
            -- (entries add up to the sum, whatever the filter)
            for _, filter in ipairs({ {}, { char = "Realm-Anna" }, { char = "Realm-Bob" }, { char = "Realm-Nobody" },
                { src = "coin" }, { srcs = { ahsale = true, ahcut = true } }, { item = 5 }, { house = "A" },
                { char = "Realm-Anna", srcs = { transfer = true, buy = true } } }) do
                local n, sum = 0, 0
                for _, x in ipairs(L.Entries(0, 2000000000, filter)) do n, sum = n + 1, sum + x.amount end
                local s = L.Sum(0, 2000000000, filter).all
                assert(sum == (s and s.amount or 0), "entries and sum differ for " .. Amounts(L.Entries(0, 2000000000, filter)))
            end
        end)
        time, UnitName, IF.db.ledger, _G.GetMoneyString = wasTime, wasName, wasLedger, wasMoney
        IF.Finances.Window.sel = 1
        if not ok then error(e, 0) end
    end },
    -- (S-233: the longest list of sources and of bookings stays in its frame and every row can be reached)
    { name = "finances: the longest lists scroll inside the frame", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Finances and IF.Ledger) then return end
        local F, L, V = IF.Finances, IF.Ledger, IF.Finances.Window
        local wasTime, wasName, wasLedger, wasMoney = time, UnitName, IF.db.ledger, rawget(_G, "GetMoneyString")
        IF.db.ledger = nil
        _G.GetMoneyString = function(c) return tostring(c) end
        local ok, e = pcall(function()
            local b = os.time({ year = 2026, month = 6, day = 10, hour = 12 })
            time = function(t) if t then return os.time(t) end return b end
            UnitName = function() return "Anna" end
            local codes = { "coin", "quest", "sell", "buy", "repair", "training", "flight", "mail", "trade", "transfer",
                "guildbank", "barber", "unknown", "ahsale" }
            for i, code in ipairs(codes) do L.Book(code, 100 + i) end
            V.mode, V.period, V.all, V.sel, V.top, V.detail = 1, 3, false, 1, 1, nil
            F.Open()
            local layout = F.Layout
            assert(#F.Data(false, false).sources == #codes and #codes == 14, "every source present")
            local reached = {}
            for step = 1, #codes do
                V:Render()
                local shown = 0
                for i, r in ipairs(V.rows) do
                    if r:IsShown() then
                        shown = shown + 1
                        local _, _, _, _, y = r:GetPoint(1)
                        assert(-y == layout.rowTop(i) and -y + r:GetHeight() <= V.list:GetHeight(),
                            ("row %d reaches %s of %s"):format(i, -y + r:GetHeight(), V.list:GetHeight()))
                        if r.index == V.sel then reached[V.sel] = true end
                    end
                end
                assert(shown == layout.rows, "rows shown: " .. shown)
                V.Press("DOWN", true)
            end
            assert(V.sel == 14, "the pick reached the end: " .. V.sel)
            for i = 1, 14 do assert(reached[i], "row " .. i .. " never shown lit") end
            assert(layout.rowTop(layout.rows) + layout.rowH <= layout.listH, "rows fit the list's height")
            -- (one source's 40 bookings, the same)
            IF.db.ledger = nil
            for i = 1, 40 do L.Book("sell", i, 5, 1) end
            V.sel, V.top, V.detail = 1, 1, nil
            F.Open()
            V.Press("A", true)
            assert(V.detail == "sell" and V.count == 40, "40 bookings: " .. tostring(V.count))
            for _ = 1, 39 do V.Press("DOWN", true) end
            assert(V.sel == 40 and V.rows[layout.rows]:IsShown() and V.rows[layout.rows].index == 40, "the last booking in the last row")
            V.Press("B", false)
            assert(not V.detail, "back")
            -- (nothing booked: clicking the placeholder row does nothing)
            IF.db.ledger = nil
            V.sel, V.top, V.detail = 1, 1, nil
            F.Open()
            assert(V.count == 0 and V.rows[1]:IsShown(), "the placeholder row")
            V.rows[1]:GetScript("OnClick")(V.rows[1])
            V:Render()
            assert(V.sel == 1 and not V.detail, "the placeholder opened nothing")
        end)
        time, UnitName, IF.db.ledger, _G.GetMoneyString = wasTime, wasName, wasLedger, wasMoney
        if not ok then error(e, 0) end
    end },
    -- (S-235: five kinds of event, in time order from either store; rare loot only, and only the player's own)
    { name = "diary: a day shows level, quest, zone, death and blue loot in time order", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Diary) then return end
        local Dy = IF.Diary
        local was = { IF.charDB.diary, rawget(_G, "C_DateAndTime"), rawget(_G, "GetRealZoneText"),
            C_Item.GetItemQualityByID, rawget(_G, "LOOT_ITEM_SELF"), rawget(_G, "LOOT_ITEM_PUSHED_SELF"),
            rawget(_G, "LOOT_ITEM_CREATED_SELF") }
        local ok, e = pcall(function()
            IF.charDB.diary = nil
            local at, today = 0, 10
            _G.C_DateAndTime = { GetCurrentCalendarTime = function()
                return { year = 2026, month = 6, day = today, monthDay = today, hour = math.floor(at / 60), minute = at % 60 }
            end }
            _G.GetRealZoneText = function() return "Westfall" end
            local quality = { [101] = 3, [102] = 2, [103] = 0 }
            C_Item.GetItemQualityByID = function(id) return quality[id] end
            _G.LOOT_ITEM_SELF, _G.LOOT_ITEM_PUSHED_SELF, _G.LOOT_ITEM_CREATED_SELF =
                "You receive loot: %s.", "You receive item: %s.", "You create: %s."
            local function Link(id) return ("|cnIQ3:|Hitem:%d::::::::|h[Item %d]|h|r"):format(id, id) end
            local function Fire(minutes, event, ...) at = minutes; Dy.Handle(event, ...) end
            -- (out of time order on purpose; the green and grey ones, another's, a made one: none of them)
            Fire(580, "CHAT_MSG_LOOT", "You receive loot: " .. Link(101))
            Fire(581, "CHAT_MSG_LOOT", "You receive loot: " .. Link(102))
            Fire(582, "CHAT_MSG_LOOT", "You receive loot: " .. Link(103))
            Fire(583, "CHAT_MSG_LOOT", "Bob receives loot: " .. Link(101))
            Fire(584, "CHAT_MSG_LOOT", "You create: " .. Link(101))
            Fire(550, "QUEST_TURNED_IN", 77, 100, 10)
            Fire(540, "PLAYER_LEVEL_UP", 12)
            Fire(570, "PLAYER_DEAD")
            Fire(560, "ZONE_CHANGED_NEW_AREA")
            Fire(561, "ZONE_CHANGED_NEW_AREA")
            local function Kinds(day)
                local out = {}
                for _, x in ipairs(day) do out[#out + 1] = x.k end
                return table.concat(out, ",")
            end
            local day = Dy.Day("2026-06-10")
            assert(Kinds(day) == "level,quest,zone,death,loot", "the day: " .. Kinds(day))
            assert(tonumber(day[1].a) == 12 and tonumber(day[5].a) == 101, "level and item")
            -- (the same item again: its count grows, no new entry)
            Fire(590, "CHAT_MSG_LOOT", "You receive loot: " .. Link(101) .. "|rx2")
            assert(Kinds(Dy.Day("2026-06-10")) == "level,quest,zone,death,loot" and tonumber(Dy.Day("2026-06-10")[5].b) == 3,
                "the item counted on its line")
            -- (an earlier day, written last: the days come newest first)
            today = 9
            Fire(500, "PLAYER_LEVEL_UP", 11)
            local days = Dy.Days()
            assert(#days == 2 and days[1] == "2026-06-10" and days[2] == "2026-06-09", "the days, newest first")
        end)
        IF.charDB.diary, _G.C_DateAndTime, _G.GetRealZoneText, C_Item.GetItemQualityByID,
            _G.LOOT_ITEM_SELF, _G.LOOT_ITEM_PUSHED_SELF, _G.LOOT_ITEM_CREATED_SELF = unpack(was, 1, 7)
        if not ok then error(e, 0) end
    end },
    -- (S-235: the longest day pages inside the frame and every line can be reached)
    { name = "diary: the longest day pages inside the frame", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Diary) then return end
        local Dy = IF.Diary
        local V, layout = Dy.Window, Dy.Layout
        local was = { IF.charDB.diary, rawget(_G, "C_DateAndTime") }
        local ok, e = pcall(function()
            IF.charDB.diary = nil
            _G.C_DateAndTime = { GetCurrentCalendarTime = function()
                return { year = 2026, month = 6, day = 10, monthDay = 10, hour = 9, minute = 0 }
            end }
            for level = 1, 205 do Dy.Handle("PLAYER_LEVEL_UP", level) end
            assert(#Dy.Day("2026-06-10") == 200, "a day's lines are capped: " .. #Dy.Day("2026-06-10"))
            Dy.Open()
            V:Render()
            local reached = 0
            for _ = 1, 20 do
                for i = 1, layout.rows do
                    local r = V.rowFrames[i]
                    if r:IsShown() then
                        local _, _, _, _, y = r:GetPoint(1)
                        assert(-y == layout.rowTop(i) and -y + r:GetHeight() <= layout.panelH,
                            ("line %d reaches %s of %s"):format(i, -y + r:GetHeight(), layout.panelH))
                        reached = math.max(reached, r.index)
                    end
                end
                V.Press("RB", true)
            end
            assert(reached == 200, "the last line reached: " .. reached)
            assert(layout.rowTop(layout.rows) + layout.rowH <= layout.panelH, "the rows fit the panel")
            Dy.Toggle()
        end)
        IF.charDB.diary, _G.C_DateAndTime = unpack(was, 1, 2)
        if not ok then error(e, 0) end
    end },
    -- (S-393: Y switches the views, LB / RB page the weeks and stop at this one, X takes all characters, A opens the picked day)
    { name = "diary week: Y switches the views, the weeks stop at this one, A opens the picked day", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Diary and IF.Diary.Window) then return end
        local Dy = IF.Diary
        local V = Dy.Window
        local was = IF.charDB.diary
        local ok, e = pcall(function()
            local key = date("%Y-%m-%d")
            IF.charDB.diary = { v = 1, d = { [key] = { "720;level;21" } } }
            Dy.Open()
            V.Press("Y", true)
            assert(V.mode == "week", "Y opens the week view")
            V.Press("LB", true)
            assert(V.ago == 1, "LB goes a week back: " .. V.ago)
            V.Press("RB", true)
            V.Press("RB", true)
            assert(V.ago == 0, "RB stops at this week")
            V.Press("X", true)
            assert(V.all == true, "X takes all characters")
            V.Press("X", true)
            assert(V.all == false, "X gives them back")
            V.Press("A", true)
            assert(V.mode == "days" and V.days[V.sel] == key, "A opens today in the day view")
            V.Press("Y", true)
            assert(V.mode == "week", "Y from the day view goes to the week")
            Dy.Toggle()
        end)
        IF.charDB.diary = was
        if not ok then error(e, 0) end
    end },
    -- (What now?: the rows walk by the pad, LB / RB jump, A and X, the list's frame, the messages; the round from a stand-in)
    { name = "what now: rows, jumps, waypoint, Wiki, frame and messages", fn = function()
        -- (in the run when all or its folder is named: then it must be there)
        local inRun = false
        for _, a in ipairs(arg or {}) do
            if a == "all" or a == "ImprovedForever_WhatNow" then inRun = true end
        end
        if BARE or not inRun then return end
        local IF = rawget(_G, "ImprovedForever")
        assert(IF.WhatNow and IF.ZoneMap, "What now? is not loaded")
        local W, V, ZM, GD = IF.WhatNow, IF.WhatNow.Window, IF.ZoneMap, IF.GameData
        local function check(ok, msg) if not ok then error(msg, 0) end end
        local function hasX() for _, d in ipairs(W.legend.defs or {}) do if d[1] == "PAD3" then return true end end return false end
        local saved = {}
        local function Set(t, k, v)
            saved[#saved + 1] = { t, k, rawget(t, k) }
            rawset(t, k, v)
        end
        local function Station(i, quests)
            local st = { spot = { area = 12, x = 10 * i, y = 20 }, xp = 100 * i, name = "Station " .. i, steps = {} }
            for q = 1, quests do
                st.steps[#st.steps + 1] = { quest = i * 100 + q, name = "Quest " .. q, xp = 50,
                    kind = q == 1 and "turnin" or "objective" }
            end
            return st
        end
        local realQ, round = GD.Q, nil
        local layer = { layerWidth = 1024, layerHeight = 512, tileWidth = 256, tileHeight = 256 }
        local files = {}
        for i = 1, 8 do files[i] = 1000 + i end
        local ok, e = pcall(function()
            Set(C_Map, "GetMapArtLayers", function() return { layer } end)
            Set(C_Map, "GetMapArtLayerTextures", function() return files end)
            Set(_G, "C_MapExplorationInfo", { GetExploredMapTextures = function() return {} end })
            Set(ZM, "PlayerArea", function() return 12, 1429 end)
            Set(GD, "ZoneRound", function() return round end)
            Set(GD, "NextZone", function() return nil end)
            -- (the rows: station 1 open first; the pad walks them, LB / RB jump between stations)
            round = { Station(1, 1), Station(2, 2), Station(3, 1) }
            round.group, round.dungeon, round.count = {}, {}, 4
            Set(IF, "Wiki", nil)
            W.Open()
            check(W.win:IsShown() and V.open == "s12:10:20" and V.pick == "s12:10:20", "the first station is not open and picked")
            check(#V:Rows() == 4, "the rows of the round: " .. #V:Rows())
            check(not hasX(), "X is offered without the Wiki")
            V.Press("DOWN", true)
            check(V.pick == "s12:10:20#101" and V.open == "s12:10:20", "DOWN does not go to the station's quest")
            V.Press("DOWN", true)
            check(V.open == "s12:20:20" and V.pick == "s12:20:20", "DOWN does not open the next station")
            V.Press("DOWN", true)
            check(V.pick == "s12:20:20#201", "DOWN does not go to the quest of the open station")
            V.Press("LB", true)
            check(V.open == "s12:10:20", "LB does not go to the previous station")
            V.Press("RB", true)
            check(V.open == "s12:20:20", "RB does not go to the next station")
            V.Press("RB", true)
            check(V.open == "s12:30:20", "RB does not go to the station after")
            V.Press("RB", true)
            check(V.open == "s12:30:20", "RB goes past the last station")
            V.Press("UP", true)
            check(V.pick == "s12:20:20" and V.open == "s12:20:20", "UP does not go back row by row")
            -- (A: no waypoint, the window stays; with one, it closes)
            local spot, said
            Set(IF, "Print", function(m) said = m end)
            Set(ZM, "Waypoint", function(s) spot = s return false end)
            V.Press("A", true)
            check(W.win:IsShown() and spot and spot.x == 20, "A without a waypoint closed the window")
            check(said and said:find("waypoint"), "A without a waypoint said nothing in chat")
            Set(ZM, "Waypoint", function(s) spot = s return true end)
            V.Press("A", true)
            check(not W.win:IsShown() and spot.x == 20, "A with a waypoint did not close the window")
            -- (X: the station's first quest in the Wiki; without the Wiki nothing)
            W.Open()
            local opened
            Set(IF, "Wiki", { OpenQuest = function(id) opened = id return true end })
            V.Press("X", true)
            check(opened == 101 and not W.win:IsShown(), "X did not open the first quest of the station")
            Set(IF, "Wiki", { OpenQuest = function() return false end })
            W.Open()
            check(hasX(), "X is not offered with the Wiki")
            V.Press("X", true)
            check(W.win:IsShown(), "X closed the window when the Wiki page did not open")
            Set(IF, "Wiki", nil)
            W.Open()
            check(not hasX(), "X is offered without the Wiki")
            V.Press("X", true)
            check(W.win:IsShown(), "X without the Wiki closed the window")
            W.win:Hide()
            Set(IF, "InCombat", function() return true end)
            W.Open()
            check(not W.win:IsShown(), "the window opened in combat")
            Set(IF, "InCombat", function() return false end)
            -- (the messages: no QuestieDB, no position, no quests; the list is then not shown)
            Set(GD, "Q", function() return nil end)
            W.Open()
            check(not W.list:IsShown() and W.note:IsShown() and V.message:find("QuestieDB"), "no QuestieDB says nothing")
            W.win:Hide()
            Set(GD, "Q", realQ)
            Set(ZM, "PlayerArea", function() return nil end)
            W.Open()
            check(not W.list:IsShown() and V.message:find("map"), "no position says nothing")
            W.win:Hide()
            Set(ZM, "PlayerArea", function() return 12, 1429 end)
            round = { group = {}, dungeon = {}, count = 0 }
            W.Open()
            check(not W.list:IsShown() and V.message:find("no quests"), "no quests say nothing")
            W.win:Hide()
            -- (the next zone: a row last in the list under 3 quests, none from 3 on; A sets its waypoint)
            local nextCalls = 0
            Set(GD, "NextZone", function() nextCalls = nextCalls + 1 return { area = 13, count = 7, spot = { area = 13, x = 30, y = 40 } } end)
            round = { Station(1, 1), Station(2, 1) }
            round.group, round.dungeon, round.count = {}, {}, 2
            W.Open()
            check(V.nextRow and V.nextRow.spot.area == 13 and V.nextRow.cells[1] == "7 quests", "the next zone row is missing under 3 quests")
            check(V:Rows()[#V:Rows()] == V.nextRow, "the next zone row is not the last row")
            for _ = 1, 8 do V.Press("DOWN", true) end
            check(V.pick == "n", "the next zone row cannot be picked")
            V:Load()
            check(V.pick == "n" and V.open == "n", "a reload dropped the picked next zone row")
            local spot2
            Set(ZM, "Waypoint", function(s) spot2 = s return true end)
            V.Press("A", true)
            check(spot2 and spot2.area == 13 and spot2.x == 30 and not W.win:IsShown(), "A on the next zone row did not set its waypoint and close")
            round = { Station(1, 1), Station(2, 1), Station(3, 1) }
            round.group, round.dungeon, round.count = {}, {}, 3
            local before = nextCalls
            W.Open()
            check(V.nextRow == nil and nextCalls == before, "a zone with 3 quests offers a next zone")
            W.win:Hide()
            Set(GD, "NextZone", function() return { area = 13, count = 5, spot = { area = 13, x = 30, y = 40 } } end)
            round = { group = {}, dungeon = {}, count = 0 }
            W.Open()
            check(W.list:IsShown() and W.note:IsShown() and V.message:find("no quests") and V.nextRow, "no quests do not stand above the next zone row")
            local _, anchor, anchorPoint, _, mapY = W.mapPanel:GetPoint(1)
            -- (the map panel keeps the window's top: lifted by the list's 24 that the message moves it down)
            check(anchor == W.list and anchorPoint == "TOPRIGHT" and mapY == 24, "the map panel moved with the list for the message")
            W.win:Hide()
            -- (two stations at one spot, as a hub's turn-in comes back: each its own row, the pad reaches the later one)
            local hub = Station(1, 1)
            local back = Station(3, 1)
            back.spot = hub.spot
            round = { hub, Station(2, 1), back }
            round.group, round.dungeon, round.count = {}, {}, 3
            W.Open()
            for _ = 1, 4 do V.Press("DOWN", true) end
            check(V.open == V.stationRows[3].key and V.open ~= V.stationRows[1].key, "the later station at the same spot is not reached")
            check(V.pick == V.open, "the later station is not picked")
            local m1, m2, m3 = V.stationRows[1].mark, V.stationRows[2].mark, V.stationRows[3].mark
            check(m1 == m3 and m1 ~= m2, "stations at one spot do not share their mark on the map")
            check(m1.text:GetText() == "1·3" and m2.text:GetText() == "2", "the shared mark does not name both stations: " .. tostring(m1.text:GetText()))
            W.win:Hide()
            -- (the round's centres move on a reload: the picked station and quest stay picked)
            round = { Station(1, 1), Station(2, 1) }
            round.group, round.dungeon, round.count = {}, {}, 2
            W.Open()
            for _ = 1, 2 do V.Press("DOWN", true) end
            local st2 = V.open
            check(st2 == V.stationRows[2].key, "station 2 is not open")
            V.Press("DOWN", true)
            check(V.pick == st2 .. "#201", "the quest of station 2 is not picked")
            local moved = Station(2, 1)
            moved.spot = { area = 12, x = 55, y = 60 }
            round = { Station(1, 1), moved }
            round.group, round.dungeon, round.count = {}, {}, 2
            V:Load()
            check(V.open == V.stationRows[2].key and V.open ~= st2, "the round's moved centre dropped the open station")
            check(V.pick == V.open .. "#201", "the picked quest was not kept after a reload")
            W.win:Hide()
            -- (the frame: 41 quests in one station and ten stations, every row inside the list, the window's size kept)
            round = { Station(1, 41) }
            for i = 2, 10 do round[i] = Station(i, 1) end
            round.group, round.dungeon, round.count = {}, {}, 50
            W.Open()
            local L = W.Layout
            local function Fits()
                check(W.win:GetHeight() == L.h and W.list:GetHeight() == L.listH, "the window's size moved")
                local shown = false
                for i, r in ipairs(W.list.rows) do
                    if r:IsShown() then
                        local _, _, _, _, y = r:GetPoint(1)
                        check(-y >= 0 and -y + r:GetHeight() <= L.listH, ("row %d stands outside the list"):format(i))
                        if r.index == V:Index(V.pick) then shown = true end
                    end
                end
                check(shown, "the picked row is not shown")
            end
            Fits()
            for _ = 1, 41 do
                V.Press("DOWN", true)
                Fits()
            end
            check(V.pick == "s12:10:20#141", "the last quest is not picked: " .. tostring(V.pick))
            local _, rel, _, x = W.mapPanel:GetPoint(1)
            check(rel == W.list and x == L.gap, "the map overlaps the list")
            W.win:Hide()
        end)
        for i = #saved, 1, -1 do rawset(saved[i][1], saved[i][2], saved[i][3]) end
        if not ok then error(e, 0) end
    end },
    -- (the rares by map, from the stand-in: Mother Fang in Elwynn Forest, none in an instance)
    { name = "rares by map", fn = function()
        local GD = rawget(_G, "ImprovedForever") and ImprovedForever.GameData
        if not (GD and GD.Rares) or BARE then return end
        local fang
        for _, r in ipairs(GD.Rares()[1429] or {}) do
            if r.id == 471 then fang = r end
        end
        assert(fang and fang.name == "Mother Fang" and #fang.points > 0, "Mother Fang not on Elwynn Forest's map")
        for _, list in pairs(GD.Rares()) do
            for _, r in ipairs(list) do assert(r.points[1][1] >= 0, r.name .. ": an instance's spawn on a map") end
        end
    end },
    -- (no QuestieDB: every reader leaves its part out and raises nothing)
    { name = "no quest data", fn = function()
        if not BARE then return end
        local IF = ImprovedForever
        local GD = IF.GameData
        assert(GD.Q() == nil, "GD.Q found data in a run without any")
        local function none(v, what)
            assert(v == nil or (type(v) == "table" and next(v) == nil), what .. " answered " .. tostring(v))
        end
        none(GD.ItemQuests(25), "ItemQuests")
        none(GD.QuestItems(1), "QuestItems")
        none(GD.QuestNpc("Hogger"), "QuestNpc")
        none(GD.NpcByName("Hogger"), "NpcByName")
        none(GD.Rares(), "Rares")
        assert(GD.SoldByVendor(25) == false and GD.QuestOpen(1) == false, "SoldByVendor / QuestOpen")
        local W = IF.Wiki
        if W then
            none(W.Quest(1), "Wiki Quest")
            none(W.Creature(1), "Wiki Creature")
            none(W.Thing(1), "Wiki Thing")
            none(W.Loot(1), "Wiki Loot")
            none(W.Drops(25).creatures, "Wiki Drops")
            none(W.People(25), "Wiki People")
            none(W.Quests(25), "Wiki Quests")
            none(W.Trainers(2018, 164), "Wiki Trainers")
            W.ToggleSearch()
            W.ToggleSearch()
            -- (the pages say why they are short)
            local said = W.Page("item", 2589):notes()
            assert(said[#said] == W.NoData() and W.NoData():find("QuestieDB"), "an item's page names no QuestieDB")
        end
        -- (what stays: the portraits and the trainers' asks)
        assert(GD.Display(3) == 987, "portrait of NPC 3")
        assert(GD.TrainerAsks(2153) == 15, "skill a trainer asks")
        assert(IF.GameData.LearnRank(2153) == 15, "LearnRank")
    end },
    -- (GameData over a library of rows made for it)
    { name = "GameData over a library", fn = function()
        if BARE then return end
        local lib = {
            Item = Entity({
                [100] = { relatedQuests = { 5 } }, [101] = {}, [102] = { startQuest = 7 }, [103] = {}, [104] = {},
                [105] = { vendors = { 50 } }, [106] = { relatedQuests = { 6 } },
            }),
            Npc = Entity({
                [200] = { name = "Twin" }, [201] = { name = "Twin" }, [202] = { name = "Giver" },
                [203] = { name = "Elder" },
                [300] = { name = "Selten Eins", raw = "Rare One", rank = 4, minLevel = 10,
                    spawns = { [10] = { { 40, 50 } } } },
                [301] = { name = "Instanz", rank = 2, spawns = { [20] = { { -1, -1 } } } },
                [302] = { name = "Elite", rank = 1, spawns = { [10] = { { 40, 50 } } } },
            }),
            Object = Entity({ [400] = { name = "Makrelenschwarm", raw = "School of Mackerel" },
                [401] = { name = "Friedensblume", raw = "Peacebloom" }, [402] = { name = "Truhe" } }),
            Quest = Entity({
                [5] = { name = "Q5", startedBy = { { 200, 201 } }, finishedBy = { { 204 } },
                    objectivesText = { "Bring it.", "", "It is far." } },
                [6] = { name = "Q6", objectives = { [3] = { { 101, "a" }, { 106, "b" } } } },
                [8] = { name = "Q8", sourceItemId = 103 },
                [9] = { name = "Q9", requiredSourceItems = { 104 } },
                [10] = { name = "Q10", startedBy = { { 203 } }, preQuestGroup = { 5 } },
                [11] = { name = "Q11", startedBy = { { 200 } } },
                [12] = { name = "Q12", finishedBy = { { 202 } } },
            }),
            Support = { Get = function()
                return { private = { areaIdToUiMapId = "return { [10] = 999, [20] = 1430 }",
                    areaIdToUiMapIdOverride = "return { [10] = 1429 }" } }
            end },
        }
        local function Load()
            local IF = { OnLogin = function() end, NpcData = { displays = { [201] = 77 } } }
            assert(loadfile(ROOT .. "ImprovedForever/GameData.lua"))("ImprovedForever", IF)
            return IF.GameData
        end
        local function List(t) return table.concat(t or {}, ",") end
        local getter, global = rawget(_G, "GetLibQuestieDB"), rawget(_G, "LibQuestieDB")
        local log, done = C_QuestLog.GetLogIndexForQuestID, C_QuestLog.IsQuestFlaggedCompleted
        local wiki, wikiQ = ImprovedForever and ImprovedForever.Wiki, nil
        wikiQ = wiki and wiki.Q
        local ok, e = pcall(function()
            -- (found through GetLibQuestieDB, though the old global is there too)
            local old = { RequireContract = function() return true end }
            rawset(_G, "GetLibQuestieDB", function(contract, addon)
                assert(contract == 6 and addon == "ImprovedForever", "asked for the wrong contract")
                return lib
            end)
            rawset(_G, "LibQuestieDB", old)
            local GD = Load()
            assert(GD.Q() == lib, "the library not found through GetLibQuestieDB")
            C_QuestLog.GetLogIndexForQuestID = function(id) return id == 12 and 1 or nil end
            local completed = {}
            C_QuestLog.IsQuestFlaggedCompleted = function(id) return completed[id] or false end
            -- items
            local starts, related = GD.ItemQuests(100)
            assert(starts == nil, "a startQuest of 0 read as a quest: " .. tostring(starts))
            assert(List(related) == "5", "related quests: " .. List(related))
            starts, related = GD.ItemQuests(102)
            assert(starts == 7 and related == nil, "an item that starts a quest")
            assert(List(select(2, GD.ItemQuests(101))) == "6", "a quest known only by its objective")
            assert(List(select(2, GD.ItemQuests(103))) == "8", "a quest known only by its source item")
            assert(List(select(2, GD.ItemQuests(104))) == "9", "a quest known only by its required source items")
            assert(List(select(2, GD.ItemQuests(106))) == "6", "a quest counted twice")
            assert(GD.ItemQuests(998) == nil and select(2, GD.ItemQuests(998)) == nil, "quests of an unknown item")
            assert(GD.SoldByVendor(105) and not GD.SoldByVendor(100) and not GD.SoldByVendor(998), "SoldByVendor")
            assert(List(GD.QuestItems(6)) == "101,106", "QuestItems(6): " .. List(GD.QuestItems(6)))
            assert(List(GD.QuestItems(5)) == "100", "QuestItems(5): " .. List(GD.QuestItems(5)))
            assert(List(GD.QuestItems(8)) == "103" and List(GD.QuestItems(9)) == "104", "QuestItems by source item")
            -- NPCs: a name of two NPCs, one quest of both counted once
            local kind, ids = GD.QuestNpc("Twin")
            assert(kind == "start" and List(ids) == "5,11", "QuestNpc Twin: " .. tostring(kind) .. " " .. List(ids))
            kind, ids = GD.QuestNpc("Giver")
            assert(kind == "end" and List(ids) == "12", "QuestNpc Giver: " .. tostring(kind) .. " " .. List(ids))
            assert(GD.QuestNpc("Elder") == nil, "a quest after a group quest not done is open")
            completed[5] = true
            kind, ids = GD.QuestNpc("Elder")
            assert(kind == "start" and List(ids) == "10", "a quest after a group quest done")
            assert(GD.QuestFinisherNpc(12) == 202 and GD.QuestFinisherNpc(10) == nil, "QuestFinisherNpc")
            assert(GD.NpcByName("Twin") == 201, "the NPC with a portrait: " .. tostring(GD.NpcByName("Twin")))
            assert(GD.NpcByName("Giver") == 202 and GD.NpcByName("Nobody") == nil, "NpcByName")
            assert(List(GD.QuestObjectivesText(5)) == "Bring it.,It is far.", "an empty objective line kept")
            -- zones, rares
            assert(GD.ZoneTable("areaIdToUiMapId")[10] == 1429, "the override on top")
            local rares = GD.Rares()
            assert(#(rares[1429] or {}) == 1 and rares[1429][1].id == 300, "rares of Elwynn: " .. tostring(rares[1429]))
            assert(rares[1429][1].name == "Selten Eins" and rares[1429][1].lo == 10 and rares[1429][1].hi == 10
                and not rares[1429][1].elite, "a rare's fields")
            assert(rares[1430] == nil, "a rare in an instance on the map")
            assert(GD.EnglishName(lib.Object, 400) == "School of Mackerel", "EnglishName")
            assert(GD.EnglishName(lib.Object, 402) == "Truhe", "EnglishName without a raw name")
            -- the Wiki tells what is gathered by the English name, not the shown one
            if wiki and wiki.Gathered then
                wiki.Q = function() return lib end
                assert(wiki.Gathered(400) == "fish", "a school of fish under a German name")
                assert(wiki.Gathered(402) == nil, "a chest gathered")
                assert(wiki.Gathered(401) == "herb", "Peacebloom under a German name")
            end
            -- the library found through the old global alone
            rawset(_G, "GetLibQuestieDB", nil)
            assert(Load().Q() == old, "the library not found through the global")
            -- neither: no data
            rawset(_G, "LibQuestieDB", nil)
            assert(Load().Q() == nil, "data without a library")
        end)
        rawset(_G, "GetLibQuestieDB", getter)
        rawset(_G, "LibQuestieDB", global)
        C_QuestLog.GetLogIndexForQuestID, C_QuestLog.IsQuestFlaggedCompleted = log, done
        if wiki then wiki.Q = wikiQ end
        if not ok then error(e, 0) end
    end },
    -- (S-381: a zone's quests by state; grey, done, pre-quest, group, dungeon and missing XP rules)
    { name = "a zone's quests by state", fn = function()
        if BARE then return end
        local lib = {
            Npc = Entity({
                [500] = { name = "Giver", spawns = { [10] = { { 40, 50 } } } },
                [501] = { name = "Far", spawns = { [20] = { { 30, 30 } } } },
                [502] = { name = "Finisher", spawns = { [10] = { { 60, 60 } } } },
            }),
            Object = Entity({ [700] = { name = "Chest", spawns = { [10] = { { 25, 35 } } } } }),
            Item = Entity({ [3001] = { name = "Tusk", npcDrops = { 500, 501 } }, [3002] = { name = "Ore", objectDrops = { 700 } } }),
            Quest = Entity({
                [600] = { name = "Open", questLevel = 10, startedBy = { { 500 } }, finishedBy = { { 502 } } },
                [601] = { name = "Grey", questLevel = 1, startedBy = { { 500 } } },
                [602] = { name = "Done", questLevel = 10, startedBy = { { 500 } } },
                [603] = { name = "After 600", questLevel = 10, startedBy = { { 500 } }, preQuestGroup = { 600 } },
                [604] = { name = "Dungeon", questLevel = 10, startedBy = { { 500 } }, zoneOrSort = 34 },
                [605] = { name = "Group", questLevel = 10, startedBy = { { 500 } } },
                [606] = { name = "Repeat", questLevel = 10, startedBy = { { 500 } }, specialFlags = 1 },
                [607] = { name = "No XP", questLevel = 10, startedBy = { { 500 } } },
                [608] = { name = "In log", questLevel = 10, objectives = { { { 500, "Talk" } } } },
                [609] = { name = "Ready", questLevel = 10, finishedBy = { { 502 } } },
                [610] = { name = "Elsewhere", questLevel = 10, startedBy = { { 501 } } },
                [611] = { name = "Hallow", questLevel = 10, startedBy = { { 500 } }, zoneOrSort = -21 },
                [612] = { name = "Credit", questLevel = 10, objectives = { [5] = { { { 501, 500 }, 501, "Credit" } } } },
                [615] = { name = "Collect", questLevel = 10, objectives = { {}, {}, { { 3001 }, { 3002 } } } },
                [616] = { name = "Explore", questLevel = 10, triggerEnd = { "There", { [10] = { { 70, 20 } } } } },
                [617] = { name = "Overtaken", questLevel = 10, startedBy = { { 500 } }, nextQuestInChain = 602 },
                [618] = { name = "Tailors", questLevel = 10, startedBy = { { 500 } }, requiredSkill = { 197, 50 } },
                [613] = { name = "Boars", questLevel = 10, objectives = { { { 500, "Boar" }, { 502, "Wolf" } } } },
                [614] = { name = "Speak", questLevel = 10, finishedBy = { { 502 } } },
            }),
            Support = { Get = function(name)
                if name == "QuestXP" then
                    return { db = { [600] = { 0, 250 }, [602] = { 0, 90 }, [608] = { 0, 0 } } }
                end
                return { private = { areaIdToUiMapId = "return {}", dungeons = { [33] = { "Dungeon Hall", { 34 } } } } }
            end },
        }
        local function Load()
            local IF = { OnLogin = function() end, NpcData = { displays = {} } }
            assert(loadfile(ROOT .. "ImprovedForever/GameData.lua"))("ImprovedForever", IF)
            return IF.GameData
        end
        local log = C_QuestLog
        local saved = {}
        for _, k in ipairs({ "GetLogIndexForQuestID", "IsQuestFlaggedCompleted", "IsComplete",
            "GetSuggestedGroupSize", "GetQuestTagInfo", "GetQuestObjectives" }) do saved[k] = log[k] end
        local getter, global = rawget(_G, "GetLibQuestieDB"), rawget(_G, "LibQuestieDB")
        local savedColor, savedColors = rawget(_G, "GetQuestDifficultyColor"), rawget(_G, "QuestDifficultyColors")
        local completed, inLog, ready = { [602] = true }, { [608] = true, [609] = true, [612] = true, [613] = true, [614] = true,
            [615] = true, [616] = true }, { [609] = true }
        local trivial, standard = {}, {}
        local savedBoards = rawget(_G, "GetNumQuestLeaderBoards")
        local ok, e = pcall(function()
            log.GetLogIndexForQuestID = function(id) return inLog[id] and id or nil end
            -- (614 has no objective; the others have one)
            rawset(_G, "GetNumQuestLeaderBoards", function(index) return index == 614 and 0 or 1 end)
            log.IsQuestFlaggedCompleted = function(id) return completed[id] or false end
            log.IsComplete = function(id) return ready[id] or false end
            log.GetSuggestedGroupSize = function(id) return id == 605 and 5 or 1 end
            log.GetQuestTagInfo = function() return nil end
            -- (the boars done, the wolves open)
            log.GetQuestObjectives = function(id)
                if id == 613 then return { { type = "monster", finished = true }, { type = "monster", finished = false } } end
                return {}
            end
            rawset(_G, "QuestDifficultyColors", { trivial = trivial, standard = standard })
            rawset(_G, "GetQuestDifficultyColor", function(level) return level < 5 and trivial or standard end)
            rawset(_G, "GetLibQuestieDB", function() return lib end)
            local zone = Load().ZoneQuests(10)
            local byId, n = {}, 0
            for _, list in pairs(zone) do
                for _, q in ipairs(list) do byId[q.id] = q; n = n + 1 end
            end
            assert(byId[601] == nil, "a grey quest listed")
            assert(byId[602] == nil, "a done quest listed")
            assert(byId[603] == nil, "a quest with a pre-quest not done listed")
            assert(byId[606] == nil, "a repeatable quest listed as available")
            assert(byId[610] == nil, "a quest with no place in the zone listed")
            assert(byId[611] == nil, "a holiday quest listed as available")
            assert(byId[612] and byId[612].state == "log", "a kill credit gives no place")
            assert(#byId[613].spots == 1 and byId[613].spots[1].x == 60, "a finished objective gives a place")
            assert(byId[615] and #byId[615].steps == 2 and byId[615].steps[1].spots[1].x == 40
                and byId[615].steps[2].spots[1].x == 25, "an item's drops give no place")
            assert(byId[616] and byId[616].spots[1].x == 70, "a place to reach gives no place")
            assert(byId[617] == nil, "a quest whose next one is done listed")
            assert(byId[618] == nil, "a quest of a profession not learned listed")
            assert(#zone.dungeon == 1 and zone.dungeon[1].id == 604, "the dungeon quest apart")
            assert(#zone.group == 1 and zone.group[1].id == 605, "the group quest apart")
            for _, q in ipairs(zone.normal) do
                assert(q.id ~= 604 and q.id ~= 605, "a group or dungeon quest in the normal list")
            end
            assert(byId[600].state == "available" and byId[608].state == "log" and byId[609].state == "ready",
                "the states of the quests")
            assert(byId[614] and byId[614].state == "ready" and byId[614].steps[1].kind == "turnin",
                "a logged quest with no objective is not ready to hand in")
            assert(byId[600].xp == 250, "a known experience")
            assert(byId[607].xp == nil and byId[608].xp == nil, "a missing experience is not 0")
            assert(#byId[600].spots == 1 and byId[600].spots[1].x == 40, "the spot of a quest's starter")
            rawset(_G, "GetLibQuestieDB", function() return nil end)
            rawset(_G, "LibQuestieDB", nil)
            assert(Load().ZoneQuests(10) == nil, "zone quests without QuestieDB")
        end)
        for k, f in pairs(saved) do log[k] = f end
        rawset(_G, "GetNumQuestLeaderBoards", savedBoards)
        rawset(_G, "GetLibQuestieDB", getter)
        rawset(_G, "LibQuestieDB", global)
        rawset(_G, "GetQuestDifficultyColor", savedColor)
        rawset(_G, "QuestDifficultyColors", savedColors)
        if not ok then error(e, 0) end
    end },
    -- (S-382: a round from the player: stations by distance and experience, a turn-in after its objectives, 150 quests in time)
    { name = "a round: stations, similar ways, turn-ins and time", fn = function()
        if BARE then return end
        local function Vec2(x, y) return { x = x, y = y, GetXY = function(self) return self.x, self.y end } end
        -- (the map's percent is 10 yards; the player stands at the map's origin)
        local function Zone(quests, npcs, xp)
            return {
                Npc = Entity(npcs), Object = Entity({}), Item = Entity({}), Quest = Entity(quests),
                Support = { Get = function(name)
                    if name == "QuestXP" then return { db = xp } end
                    if name == "ZoneDB" then
                        return { private = { areaIdToUiMapId = "return { [10] = 5 }", dungeons = {} } }
                    end
                end },
            }
        end
        local function Load()
            local IF = { OnLogin = function() end, NpcData = { displays = {} } }
            assert(loadfile(ROOT .. "ImprovedForever/GameData.lua"))("ImprovedForever", IF)
            return IF.GameData
        end
        local log, map = C_QuestLog, C_Map
        local saved = {}
        for _, k in ipairs({ "GetLogIndexForQuestID", "IsQuestFlaggedCompleted", "IsComplete", "ReadyForTurnIn",
            "GetSuggestedGroupSize", "GetQuestTagInfo", "GetQuestObjectives" }) do saved[k] = log[k] end
        local savedMap = { map.GetWorldPosFromMapPos, map.GetBestMapForUnit, map.GetPlayerMapPosition }
        local savedExplore, savedArea = C_MapExplorationInfo.GetExploredAreaIDsAtPosition, map.GetAreaInfo
        local getter = rawget(_G, "GetLibQuestieDB")
        local savedColor, savedColors = rawget(_G, "GetQuestDifficultyColor"), rawget(_G, "QuestDifficultyColors")
        local savedVector, savedBoards = rawget(_G, "CreateVector2D"), rawget(_G, "GetNumQuestLeaderBoards")
        local ok, e = pcall(function()
            rawset(_G, "CreateVector2D", Vec2)
            rawset(_G, "GetNumQuestLeaderBoards", function() return 1 end)
            map.GetWorldPosFromMapPos = function(_, p) return 1, Vec2(p.x * 1000, p.y * 1000) end
            map.GetBestMapForUnit = function() return 5 end
            map.GetPlayerMapPosition = function() return Vec2(0, 0) end
            log.IsQuestFlaggedCompleted = function() return false end
            log.IsComplete = function() return false end
            log.ReadyForTurnIn = function() return false end
            log.GetSuggestedGroupSize = function() return 1 end
            log.GetQuestTagInfo = function() return nil end
            local standard = {}
            rawset(_G, "QuestDifficultyColors", { trivial = {}, standard = standard })
            rawset(_G, "GetQuestDifficultyColor", function() return standard end)
            -- the game of a zone: its data, the quests in the log and their objectives done
            local function Game(lib, logged, objectives)
                log.GetLogIndexForQuestID = function(id) return logged[id] and 1 or nil end
                log.GetQuestObjectives = function(id) return objectives[id] or {} end
                rawset(_G, "GetLibQuestieDB", function() return lib end)
                return Load()
            end
            local npcs = {
                [800] = { name = "A", spawns = { [10] = { { 10, 0 } } } },
                [801] = { name = "B", spawns = { [10] = { { 0, 11 } } } },
                [802] = { name = "C", spawns = { [10] = { { 0, 20 } } } },
                [803] = { name = "D", spawns = { [10] = { { 10.3, 0 } } } },
            }
            local quests = {
                [710] = { name = "Near", questLevel = 10, startedBy = { { 800 } } },
                [711] = { name = "Similar", questLevel = 10, startedBy = { { 801 } } },
                [712] = { name = "Far", questLevel = 10, startedBy = { { 802 } } },
                [713] = { name = "Same place", questLevel = 10, startedBy = { { 803 } } },
            }
            local xp = { [710] = { 0, 10 }, [711] = { 0, 200 }, [712] = { 0, 999 }, [713] = { 0, 5 } }
            local rounds = Game(Zone(quests, npcs, xp), {}, {}).ZoneRound(10)
            assert(#rounds == 3, "stations of the round: " .. #rounds)
            assert(rounds[1].steps[1].quest == 711 and rounds[1].xp == 200,
                "a similar way with more experience does not come first")
            assert(#rounds[3].steps == 2 and rounds[3].xp == 15, "two quests at one place are not one station")
            -- a turn-in stands after its objectives, though it is nearer the player
            local turnin = Game(Zone({ [720] = { name = "Kill and hand in", questLevel = 10,
                objectives = { { { 804, "Kill" } } }, finishedBy = { { 805 } } } }, {
                [804] = { name = "Kill", spawns = { [10] = { { 10, 0 } } } },
                [805] = { name = "Finish", spawns = { [10] = { { 4, 0 } } } },
            }, {}), { [720] = true }, {}).ZoneRound(10)
            assert(#turnin == 2 and turnin[1].steps[1].kind == "objective" and turnin[2].steps[1].kind == "turnin",
                "a turn-in stands before its objectives")
            -- an open objective with no place here (an item) keeps the turn-in out of the round
            local unplaced = Game(Zone({ [721] = { name = "Kill and collect", questLevel = 10,
                objectives = { { { 804, "Kill" } }, {}, { { 3001, "Tusk" } } }, finishedBy = { { 805 } } } }, {
                [804] = { name = "Kill", spawns = { [10] = { { 10, 0 } } } },
                [805] = { name = "Finish", spawns = { [10] = { { 4, 0 } } } },
            }, {}), { [721] = true }, {}).ZoneRound(10)
            assert(#unplaced == 1 and #unplaced[1].steps == 1 and unplaced[1].steps[1].kind == "objective",
                "a turn-in stands before an open objective with no place")
            -- the round's count of normal quests and its group and dungeon lists; one pass over the quests
            assert(rounds.count == 4 and #rounds.group == 0 and #rounds.dungeon == 0, "the round's quest counts")
            local passes = 0
            local once = Game(Zone(quests, npcs, xp), {}, {})
            log.GetSuggestedGroupSize = function() passes = passes + 1; return 1 end
            once.ZoneQuests(10)
            local perZone = passes
            passes = 0
            once.ZoneRound(10)
            assert(perZone > 0 and passes == perZone, "the round takes one pass over the quests")
            -- a station is named by the game's area for its spot, else by its first quest; a step carries its state, level and xp
            local spotZone = Zone({ [730] = { name = "Near", questLevel = 10, startedBy = { { 800 } } },
                [731] = { name = "Unknown xp", questLevel = 10, startedBy = { { 800 } } } },
                { [800] = { name = "A", spawns = { [10] = { { 10, 0 } } } } }, { [730] = { 0, 10 } })
            local areaAt
            C_MapExplorationInfo.GetExploredAreaIDsAtPosition = function(uiMap, pos)
                assert(uiMap == 5 and pos.x <= 1 and pos.y <= 1, "the spot as fractions of the map")
                return areaAt and { areaAt } or nil
            end
            map.GetAreaInfo = function(id) return id == 77 and "Elwynn" or nil end
            local function Named(areaId)
                areaAt = areaId
                return Game(spotZone, {}, {}).ZoneRound(10)[1]
            end
            local named = Named(77)
            assert(named.name == "Elwynn" and named.spot.area == 10 and named.spot.x == 10 and named.spot.y == 0,
                "a station is named by its area and carries its spot")
            local unnamed = Named(nil)
            assert(unnamed.name == unnamed.steps[1].name, "a station without an area is named by its first quest")
            local byQuest = {}
            for _, st in ipairs(named.steps) do byQuest[st.quest] = st end
            assert(byQuest[730].state == "available" and byQuest[730].level == 10 and byQuest[730].xp == 10,
                "a step carries its quest's state, level and experience")
            assert(byQuest[731].state == "available" and byQuest[731].xp == nil, "an unknown experience stays nil")
            -- 150 quests of 20 places each: ten stations at most, and in time
            local bigQuests, bigNpcs = {}, {}
            for i = 0, 149 do
                local pts = {}
                for j = 1, 20 do pts[j] = { 1 + (i % 15) * 6 + j * 0.05, 1 + math.floor(i / 15) * 6 + j * 0.05 } end
                bigNpcs[1000 + i] = { name = "N" .. i, spawns = { [10] = pts } }
                bigQuests[900 + i] = { name = "Q" .. i, questLevel = 10, startedBy = { { 1000 + i } } }
            end
            local big = Game(Zone(bigQuests, bigNpcs, {}), {}, {})
            local began = os.clock()
            local rounds20 = big.ZoneRound(10)
            local ms = (os.clock() - began) * 1000
            assert(#rounds20 == 10, "stations of a round: " .. #rounds20)
            assert(ms <= 50, ("a round of 150 quests took %.1f ms"):format(ms))
        end)
        for k, f in pairs(saved) do log[k] = f end
        map.GetWorldPosFromMapPos, map.GetBestMapForUnit, map.GetPlayerMapPosition = savedMap[1], savedMap[2], savedMap[3]
        C_MapExplorationInfo.GetExploredAreaIDsAtPosition, map.GetAreaInfo = savedExplore, savedArea
        rawset(_G, "GetLibQuestieDB", getter)
        rawset(_G, "GetQuestDifficultyColor", savedColor)
        rawset(_G, "QuestDifficultyColors", savedColors)
        rawset(_G, "CreateVector2D", savedVector)
        rawset(_G, "GetNumQuestLeaderBoards", savedBoards)
        if not ok then error(e, 0) end
    end },
    -- (S-191: a wheel this character lacks keeps its combo; deleting such a wheel clears it by the stored value)
    { name = "a hidden wheel's combo goes with its deletion", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local MW = IF and IF.MyWheels
        if not (MW and IF.COMBOS and IF.GetComboRing) then return end
        local combo = IF.COMBOS[1]
        IF.db.combos = IF.db.combos or {}
        IF.db.combos[combo] = "my9"
        MW.Changed()
        assert(IF.db.combos[combo] == "my9", "a wheel this character lacks lost its combo")
        assert(IF.GetComboRing(combo) == "native", "the combo of a wheel not here must read native")
        MW.Delete(9)
        assert(IF.db.combos[combo] == "native", "the hidden wheel's combo stayed after its deletion")
    end },
    -- (S-191: the one pressed is the last that isn't a shoulder or a trigger)
    { name = "bind editor: a shoulder picked last is held", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P = IF and IF.Binds and IF.Binds.Editor
        local compose = P and Up(P.ComposeLive, "ComposeSpec", 0)
        if not compose then return end
        local one = compose({ picked = { "PADRSTICK", "PADLTRIGGER" } })
        local other = compose({ picked = { "PADLTRIGGER", "PADRSTICK" } })
        assert(one and one == other, "the order of picking changed the press: " .. tostring(one) .. " / " .. tostring(other))
        local two = compose({ picked = { "PADLTRIGGER", "PADRTRIGGER" } })
        assert(two and two:find("PADRTRIGGER", 1, true), "two triggers: the last is pressed")
    end },
    -- (S-191: a press casts a rank only when it was picked in the list; Highest and presses saved before cast by name)
    { name = "a press casts its own rank only when pinned", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local AC = IF and IF.Actions
        if not (AC and AC.PinnedRank) then return end
        local book, info = IF.GetSpellbookSpells, IF.SpellInfo
        local rank = "Rank 1"
        IF.GetSpellbookSpells = function()
            return {
                { name = "Heal", ranks = { { id = 1, rank = rank }, { id = 2, rank = "Rank 2" } } },
                { name = "Racial", ranks = { { id = 3 } } },
            }
        end
        IF.SpellInfo = function(id) return ({ "Heal", "Heal", "Racial" })[id] end
        local ok, e = pcall(function()
            assert(AC.Macro("spell:1") == "/cast Heal", "an unpinned rank 1 must cast by name: " .. tostring(AC.Macro("spell:1")))
            assert(AC.Macro("spell:2") == "/cast Heal", "Highest must cast by name")
            assert(AC.Macro(AC.PinnedRank(1)) == "/cast Heal(Rank 1)", "a pinned rank 1: " .. tostring(AC.Macro(AC.PinnedRank(1))))
            assert(AC.Macro(AC.PinnedRank(2)) == "/cast Heal(Rank 2)", "a pinned top rank is named")
            assert(AC.Macro(AC.PinnedRank(3)) == "/cast Racial", "a spell without a numbered rank casts by name")
            assert(IF.ActionInfo(AC.PinnedRank(1)) == "Heal", "a pinned action has its spell's name")
            rank = "Rank 9"
            assert(AC.Macro(AC.PinnedRank(1)) == "/cast Heal(Rank 1)", "the rank is kept till the book changes")
            fire("SPELLS_CHANGED")
            assert(AC.Macro(AC.PinnedRank(1)) == "/cast Heal(Rank 9)", "the rank is read again once the book changed")
        end)
        IF.GetSpellbookSpells, IF.SpellInfo = book, info
        fire("SPELLS_CHANGED")
        if not ok then error(e, 0) end
    end },
    -- (S-191: Triangle frees the presses of every rank, pinned or not, and the keys)
    { name = "unbind takes off pinned and unpinned ranks", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P = IF and IF.Binds and IF.Binds.Editor
        local AC = IF and IF.Actions
        if not (P and AC and AC.PinnedRank and IF.Override) then return end
        local card = { name = "Heal", action = "spell:2", ranks = { { id = 1, rank = "Rank 1" }, { id = 2, rank = "Rank 2" } } }
        local KeyOf = Up(P.Unbind, "KeyOf", 0)
        local keys = IF.Override.KeySettings()
        keys["F9"] = AC.PinnedRank(2)
        assert(KeyOf(card) == "F9", "a key on a pinned rank isn't found for the card")
        keys["F9"] = "spell:1"
        assert(KeyOf(card) == "F9", "a key on an unpinned rank isn't found for the card")
        keys["F9"] = nil
        local settings, entry = IF.Override.Settings(), P.Entry
        settings["PAD3"], settings["PAD4"] = "spell:1", AC.PinnedRank(2)
        P.Entry = function() return card end
        local ok, e = pcall(P.Unbind, P)
        P.Entry = entry
        local left3, left4 = settings["PAD3"], settings["PAD4"]
        settings["PAD3"], settings["PAD4"] = nil, nil
        if not ok then error(e, 0) end
        assert(left3 == nil and left4 == nil, "Triangle left a rank on a press: " .. tostring(left3) .. " / " .. tostring(left4))
    end },
    -- (S-191: a spell with one known rank: its card finds the pinned key and press another character made, Triangle frees them)
    { name = "bind editor: a spell with one known rank finds its pinned form", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P, AC, O = IF and IF.Binds and IF.Binds.Editor, IF and IF.Actions, IF and IF.Override
        if not (P and AC and AC.PinnedRank and AC.CATALOG and O) then return end
        local KeyOf = Up(P.Unbind, "KeyOf", 0)
        local BoundRank
        for _, fn in pairs(P) do
            if type(fn) == "function" then BoundRank = BoundRank or Up(fn, "BoundRank", 3) end
        end
        assert(KeyOf and BoundRank, "KeyOf / BoundRank not reached")
        local book, entry = IF.GetSpellbookSpells, P.Entry
        local keys, settings = O.KeySettings(), O.Settings()
        local ok, e = pcall(function()
            IF.GetSpellbookSpells = function()
                return { { name = "Heal", tab = "General", icon = 1, spellID = 1, ranks = { { id = 1, rank = "Rank 1" } } } }
            end
            local card
            for _, entry in ipairs(AC.CATALOG[1].entries()) do
                if entry.action == "spell:1" then card = entry end
            end
            assert(card, "the spell has no card")
            keys["F9"] = AC.PinnedRank(1)
            assert(KeyOf(card) == "F9", "a key on the pinned form isn't found for a spell with one rank")
            assert(BoundRank(card, { [AC.PinnedRank(1)] = { "PAD4" } }) == nil, "a spell with one rank has no 'Rank 1'")
            settings["PAD4"] = AC.PinnedRank(1)
            P.Entry = function() return card end
            P:Unbind()
            assert(settings["PAD4"] == nil, "Triangle left the press on the pinned form: " .. tostring(settings["PAD4"]))
            P:Unbind("key")
            assert(keys["F9"] == nil, "Triangle left the key on the pinned form")
        end)
        IF.GetSpellbookSpells, P.Entry = book, entry
        keys["F9"], settings["PAD4"] = nil, nil
        if not ok then error(e, 0) end
    end },
    -- (S-191: a key tile dragged to another key keeps the picked rank, the cursor holding the spell only)
    { name = "key tile drag keeps the pinned rank", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local AC, O, GB = IF and IF.Actions, IF and IF.Override, IF and IF.Interface and IF.Interface.GamepadBar
        local Drop = GB and GB.Apply and Up(GB.Apply, "KeyDrop", 8)
        local DragOff = GB and GB.Apply and Up(GB.Apply, "KeyDragOff", 8)
        if not (AC and AC.PinnedRank and O and O.SetKey and Drop and DragOff and IF.Binds and IF.Binds.KEY_GROUPS) then return end
        local first, second = IF.Binds.KEY_GROUPS[1][1], IF.Binds.KEY_GROUPS[1][2]
        local cursor
        local pickup, clear, combat = C_Spell.PickupSpell, rawget(_G, "ClearCursor"), IF.InCombat
        local getCursor = rawget(_G, "GetCursorInfo")
        local keys = O.KeySettings()
        local ok, e = pcall(function()
            _G.GetCursorInfo = function() if cursor then return unpack(cursor) end end
            C_Spell.PickupSpell = function(id) cursor = { "spell", 0, "spell", id }; fire("CURSOR_CHANGED") end
            _G.ClearCursor = function() cursor = nil; fire("CURSOR_CHANGED") end
            IF.InCombat = function() return false end
            keys[first] = AC.PinnedRank(1)
            DragOff(1)
            assert(keys[first] == nil, "the key tile's key is not free after the drag (is a modifier held?)")
            assert(AC.FromCursor() == "spell:1", "the plain answer must stay plain: " .. tostring(AC.FromCursor()))
            assert(AC.FromCursor(true) == AC.PinnedRank(1), "the dragged rank is lost: " .. tostring(AC.FromCursor(true)))
            Drop(2)
            assert(keys[second] == AC.PinnedRank(1), "the dropped key lost its rank: " .. tostring(keys[second]))
            -- (a rank picked up and let go, the same spell picked up from the book: plain)
            AC.Pickup(AC.PinnedRank(1))
            assert(AC.FromCursor(true) == AC.PinnedRank(1), "a picked up rank answers pinned")
            _G.ClearCursor()
            C_Spell.PickupSpell(1)
            assert(AC.FromCursor(true) == "spell:1", "a later plain pickup answered pinned: " .. tostring(AC.FromCursor(true)))
            -- (a pickup that leaves the cursor empty, a spell this character doesn't know: no pin)
            _G.ClearCursor()
            C_Spell.PickupSpell = function() end
            AC.Pickup(AC.PinnedRank(1))
            assert(AC.FromCursor(true) == nil, "an empty cursor answered pinned: " .. tostring(AC.FromCursor(true)))
        end)
        C_Spell.PickupSpell, _G.ClearCursor, _G.GetCursorInfo, IF.InCombat = pickup, clear, getCursor, combat
        keys[first], keys[second] = nil, nil
        if not ok then error(e, 0) end
    end },
    -- (S-191: the rank picked in the list is pinned in the action bound; Highest is not)
    { name = "bind editor: only a picked rank is pinned", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P = IF and IF.Binds and IF.Binds.Editor
        local AC = IF and IF.Actions
        if not (P and AC and AC.PinnedRank) then return end
        local card = { name = "Heal", ranks = { { id = 1, rank = "Rank 1" }, { id = 2, rank = "Rank 2" } } }
        local entry, bindEntry, bound = P.Entry, P.BindEntry, nil
        P.Entry = function() return card end
        P.BindEntry = function(_, e) bound = e.action end
        local ok, e = pcall(function()
            P.rankSel = nil
            P:Bind()
            assert(bound == "spell:2", "Highest must not be pinned: " .. tostring(bound))
            P.rankSel = { Heal = 2 }
            P:Bind()
            assert(bound == AC.PinnedRank(2), "the top rank picked by hand must be pinned: " .. tostring(bound))
            P.rankSel = { Heal = 1 }
            P:Bind()
            assert(bound == AC.PinnedRank(1), "Rank 1 picked must be pinned: " .. tostring(bound))
        end)
        P.Entry, P.BindEntry, P.rankSel = entry, bindEntry, nil
        if not ok then error(e, 0) end
    end },
    { name = "bind editor: BindKey and ranks", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P, AC, O = IF and IF.Binds and IF.Binds.Editor, IF and IF.Actions, IF and IF.Override
        if not (P and P.BindKey and O and O.SetKey and IF.Binds.KEY_GROUPS) then return end
        local k1, k2 = IF.Binds.KEY_GROUPS[1][1], IF.Binds.KEY_GROUPS[1][2]
        local keys, combat, confirm = O.KeySettings(), IF.InCombat, P.Confirm
        local ok, e = true
        -- (a card with one known rank moved to another key leaves a pin of that rank on a third key)
        if AC and AC.PinnedRank then ok, e = pcall(function()
            IF.InCombat = function() return false end
            P.Confirm = function() error("asked") end
            keys[k1], keys[k2] = AC.PinnedRank(1), nil
            P:BindKey({ name = "Heal", action = "spell:1", ranks = { { id = 1, rank = "Rank 1" } } }, k2)
            assert(keys[k1] == AC.PinnedRank(1), "the pinned key was cleared: " .. tostring(keys[k1]))
            assert(keys[k2] == "spell:1", "the plain spell is not on the key: " .. tostring(keys[k2]))
        end) end
        IF.InCombat, P.Confirm = combat, confirm
        keys[k1], keys[k2] = nil, nil
        if not ok then error(e, 0) end
        -- (a key holding the plain form of an older rank of the card's spell is moved)
        ok, e = pcall(function()
            IF.InCombat = function() return false end
            P.Confirm = function() error("asked") end
            keys[k1], keys[k2] = "spell:1", nil
            P:BindKey({ name = "Heal", action = "spell:2", ranks = { { id = 1, rank = "Rank 1" }, { id = 2, rank = "Rank 2" } } }, k2)
            assert(keys[k1] == nil, "old key kept: " .. tostring(keys[k1]) .. " and " .. tostring(keys[k2]))
            assert(keys[k2] == "spell:2", "the new key is not spell:2: " .. tostring(keys[k2]))
        end)
        IF.InCombat, P.Confirm = combat, confirm
        keys[k1], keys[k2] = nil, nil
        if not ok then error(e, 0) end
    end },
    -- (S-191: a burst of slot events re-applies the overrides once, and only when the wand or Square attack reads them)
    { name = "wand shoot: slot events gathered into one Apply", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Override and IF.Override.Apply and IF.AddCommand and IF.db and IF.WandShoot) then return end
        local apply, after, shoot, square = IF.Override.Apply, C_Timer.After, IF.db.wandShoot, IF.db.squareAttack
        local applied, timers = 0, {}
        IF.Override.Apply = function() applied = applied + 1 end
        C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
        local ok, e = pcall(function()
            IF.db.wandShoot, IF.db.squareAttack = nil, nil
            for _ = 1, 10 do fire("ACTIONBAR_SLOT_CHANGED", 1) end
            fire("UPDATE_MACROS")
            assert(#timers == 0 and applied == 0, "slot events with both settings off must do nothing")
            IF.db.wandShoot = true
            for _ = 1, 10 do fire("ACTIONBAR_SLOT_CHANGED", 1) end
            assert(#timers == 1 and applied == 0, "ten slot events must wait for one timer: " .. #timers)
            timers[1]()
            assert(applied == 1, "the gathered events must apply once: " .. applied)
            fire("UPDATE_MACROS")
            assert(#timers == 2, "a later burst must be gathered again")
        end)
        IF.Override.Apply, C_Timer.After = apply, after
        IF.db.wandShoot, IF.db.squareAttack = shoot, square
        if not ok then error(e, 0) end
    end },
    { name = "fishing mode: its presses aren't taken while held", fn = function()
        local Bind
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            if fn and debug.getinfo(fn).source:find("Fishing/Mode.lua", 1, true) then Bind = Bind or Up(fn, "BindPresses", 0) end
        end
        if not Bind then return end
        local isDown, set = IsKeyDown, SetOverrideBindingClick
        local held, taken = "F", 0
        rawset(_G, "IsKeyDown", function(key) return key == held end)
        rawset(_G, "SetOverrideBindingClick", function() taken = taken + 1 end)
        local ok, err = pcall(function()
            Bind(false)
            Bind(true)
            assert(taken == 0, "taken with F held")
            held = "PAD2"
            Bind(true)
            assert(taken == 0, "taken with Circle held")
            held = nil
            Bind(true)
            assert(taken == 6, "not taken after the release: " .. taken)
        end)
        held = nil
        Bind(false)
        rawset(_G, "IsKeyDown", isDown)
        rawset(_G, "SetOverrideBindingClick", set)
        if not ok then error(err, 0) end
    end },
    { name = "a ground spell is placed with A, only while it waits for a place", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local watch
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            if fn and debug.getinfo(fn).source:find("/Place.lua", 1, true) then watch = f end
        end
        assert(watch, "no watch")
        local names = { "SpellIsTargeting", "SpellCanTargetItem", "SpellCanTargetItemID", "IsKeyDown", "InCombatLockdown",
            "SetOverrideBinding", "ClearOverrideBindings" }
        local saved = {}
        for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
        local targeting, item, held, combat, bound = false, false, false, false, nil
        rawset(_G, "SpellIsTargeting", function() return targeting end)
        rawset(_G, "SpellCanTargetItem", function() return item end)
        rawset(_G, "SpellCanTargetItemID", function() return false end)
        rawset(_G, "IsKeyDown", function(key) return key == "PAD1" and held end)
        rawset(_G, "InCombatLockdown", function() return combat end)
        rawset(_G, "SetOverrideBinding", function(_, _, key, action)
            assert(not combat, "bound in combat")
            bound = key .. " " .. action
        end)
        rawset(_G, "ClearOverrideBindings", function()
            assert(not combat, "cleared in combat")
            bound = nil
        end)
        local update, event = watch.__scripts.OnUpdate, watch.__scripts.OnEvent
        local overrides = IF.db.padOverrides
        local ok, err = pcall(function()
            targeting, item = true, true
            update(watch)
            assert(not bound, "taken while an item is asked for")
            item, held = false, true
            update(watch)
            assert(not bound, "taken while held")
            held = false
            update(watch)
            assert(bound == "PAD1 CAMERAORSELECTORMOVE", "not taken: " .. tostring(bound))
            targeting, held = false, true
            update(watch)
            assert(bound, "let go before the release")
            held = false
            update(watch)
            assert(not bound, "kept after the placing")
            targeting = true
            update(watch)
            event(watch, "PLAYER_REGEN_DISABLED")
            assert(not bound, "kept into the fight")
            combat = true
            update(watch)
            assert(not bound, "taken in combat")
            combat, IF.db.padOverrides = false, false
            update(watch)
            assert(not bound, "taken with the controller's buttons off")
        end)
        IF.db.padOverrides = overrides
        targeting, held, combat = false, false, false
        update(watch)
        for _, n in ipairs(names) do rawset(_G, n, saved[n]) end
        if not ok then error(err, 0) end
    end },
    -- (a trigger or shoulder whose release the game missed: its page and targeting turned back, once, and only then)
    { name = "release: nothing of the game's stays held", fn = function()
        local names = { "GamepadMainActionBarFrame", "GamepadMode", "IsKeyDown", "HasAction", "C_ActionBar", "C_CVar", "InCombatLockdown",
            "GetBindingKey" }
        local saved, watch = {}, nil
        for _, n in ipairs(names) do saved[n] = rawget(_G, n) end
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnUpdate
            if fn and debug.getinfo(fn).source:find("Release.lua", 1, true) then watch = fn end
        end
        assert(watch, "no watch")
        local down, unit, forced, sets = {}, { activeBar = "top" }, 0, {}
        local targeting, toggle, combat, answers = false, "0", false, true
        local pushed = "NORMAL"
        local owner = { GetButtonState = function() return pushed end, IsEnabled = function() return true end,
            SetButtonState = function(_, state) pushed = state end }
        rawset(_G, "GamepadMainActionBarFrame", { PageUnit = unit, buttonOwners = { [3] = { LeftButton = owner } } })
        rawset(_G, "GetBindingKey", function(b) return b == "GAMEPADACTIONBUTTON3" and "PAD1" or nil end)
        rawset(_G, "GamepadMode", { IsTargetingModifierDown = function() return targeting end,
            IsHUDBindingModifierDown = function() return false end,
            IsBindingDown = function(b) return b == "GAMEPADLEFTTARGETMODIFIER" and down.PADLSHOULDER or false end })
        rawset(_G, "IsKeyDown", function(key) return down[key] or false end)
        rawset(_G, "HasAction", function(slot) return slot == 7 end)
        rawset(_G, "InCombatLockdown", function() return combat end)
        rawset(_G, "C_ActionBar", { ForceUpdateAction = function(slot)
            assert(slot == 7, "a slot without an action: " .. tostring(slot))
            forced = forced + 1
            if answers then unit.activeBar = "top" end
        end })
        rawset(_G, "C_CVar", { GetCVar = function(n) return n == "GamepadHudModifierUsesToggle" and toggle or "0" end,
            SetCVar = function(_, v) sets[#sets + 1] = v targeting = false end })
        local ok, err = pcall(function()
            watch()
            -- (heard by the game: left alone)
            down.PADRTRIGGER, unit.activeBar = true, "right"
            watch()
            down.PADRTRIGGER, unit.activeBar = nil, "top"
            watch()
            assert(forced == 0, "a release the game heard was forced")
            -- (missed: turned back, once)
            down.PADRTRIGGER = true
            watch()
            unit.activeBar = "right"
            watch()
            assert(forced == 0, "forced while held")
            down.PADRTRIGGER = nil
            watch() watch()
            assert(forced == 1 and unit.activeBar == "top", "the page stayed: " .. forced)
            -- (no answer from the game: not asked every frame)
            answers = false
            down.PADLTRIGGER, unit.activeBar = true, "left"
            watch()
            down.PADLTRIGGER = nil
            watch() watch() watch()
            assert(forced == 2, "asked again and again: " .. forced)
            -- (L1: held or a toggle it stays, in combat it waits, then dropped and the option as before)
            targeting, down.PADLSHOULDER = true, true
            watch()
            assert(#sets == 0, "targeting dropped while held")
            down.PADLSHOULDER, toggle = nil, "1"
            watch()
            assert(#sets == 0, "a toggled targeting dropped")
            toggle, combat = "0", true
            watch()
            assert(#sets == 0, "an option changed in combat")
            combat = false
            watch() watch()
            -- (an action button: held it stays, in combat it waits, then let up)
            pushed, down.PAD1 = "PUSHED", true
            watch()
            assert(pushed == "PUSHED", "a held action button let up")
            down.PAD1, combat = nil, true
            watch()
            assert(pushed == "PUSHED", "an action button touched in combat")
            combat = false
            watch()
            assert(pushed == "NORMAL", "an action button stayed pushed")
            assert(not targeting and #sets == 2 and sets[1] == "1" and sets[2] == "0", "the option: " .. table.concat(sets, " "))
        end)
        for _, n in ipairs(names) do rawset(_G, n, saved[n]) end
        if not ok then error(err, 0) end
    end },
    -- (S-191: the wand's layer keys run the macro of the page shown, chosen at the press by the game's button ID)
    { name = "wand shoot: a press runs what the page shown holds", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local O, W = IF and IF.Override, IF and IF.WandShoot
        local SecureButton = O and O.Apply and Up(O.Apply, "SecureButton", 0)
        if not (SecureButton and W and W.Macro and IF.Native and IF.Binds) then return end
        local names = { "GamepadMainActionBarFrame", "GamepadActionBarBindingUtil", "GetActionInfo", "GetActionText",
            "GetNumMacros", "GetMacroInfo", "GetGamePadState", "SecureHandlerWrapScript", "SecureHandlerSetFrameRef" }
        local saved = {}
        for _, k in ipairs(names) do saved[k] = rawget(_G, k) end
        local gamePad, kb, ib, apply = C_GamePad, IF.Binds.KeyOf, IF.Binds.InGame, IF.Binds.PadOverrides
        local combat, square = IF.InCombat, IF.db.squareAttack
        local ok, e = pcall(function()
            local snippet, refs, pad3 = nil, {}, nil
            local id, held = 15, true
            -- (pages 1-3 of unit slot 5 are slots 15, 25, 35)
            local info = { [15] = { "macro", 1, "" }, [25] = { "macro", 2, "" }, [35] = { "spell", 77, "spell" } }
            local texts = { [15] = "M1", [25] = "M2" }
            local macros = { { "M1", 1, "/m1" }, { "M2", 2, "/m2" } }
            local function Button(n) return { GetName = function() return n end, GetID = function() return id end,
                GetGamepadPageUnitSlotID = function() return 5 end } end
            local function Bar(n) return { Right = { ActionButton1 = Button(n) } } end
            _G.GamepadMainActionBarFrame = { PageUnit = { actionBars = { topBar = Bar("Top"), leftBar = Bar("LeftBtn"),
                rightBar = Bar("RightBtn"), bottomBar = Bar("BottomBtn") } } }
            _G.GamepadActionBarBindingUtil = { GetGamepadStorageSlotIndexFromPageAndPageUnitSlotID = function(page, unit)
                return page <= 3 and page * 10 + unit or nil end }
            _G.GetActionInfo = function(slot) if info[slot] then return unpack(info[slot]) end end
            _G.GetActionText = function(slot) return texts[slot] end
            _G.GetNumMacros = function() return #macros, 0 end
            _G.GetMacroInfo = function(i) if macros[i] then return unpack(macros[i], 1, 3) end end
            _G.GetGamePadState = function() return { buttons = { held } } end
            _G.SecureHandlerWrapScript = function(_, _, _, body) snippet = snippet or body end
            _G.SecureHandlerSetFrameRef = function(f, name, ref) refs[name] = ref; if name ~= "window" then pad3 = f end end
            C_GamePad = { ButtonBindingToIndex = function(b) return b == "PADLTRIGGER" and 0 or 1 end }
            IF.Binds.KeyOf = function(spec) return spec == "PAD3" and "PAD3" or nil end
            IF.Binds.InGame, IF.Binds.PadOverrides = function() return true end, function() return true end
            IF.InCombat = function() return false end
            IF.db.squareAttack = true
            SecureButton("S191SNIPPET")
            assert(snippet, "the button's OnClick snippet was not captured")

            -- W.Macro: a slot with a macro, with a spell, two macros of one name
            local _, layers = W.Macro()
            local lt = layers.LT
            assert(lt.macros[15] == "/m1" and lt.macros[25] == "/m2", "a slot with a macro gives its text")
            assert(lt.macros[35] == false, "a slot with a spell gives no text, so /click")
            assert(lt.click == "/click LeftBtn LeftButton true", "the click: " .. tostring(lt.click))
            info[15], texts[15], macros = { "macro", 2, "spell" }, "Dup", { { "Dup", 1, "/a" }, { "Dup", 2, "/b" } }
            local _, l2 = W.Macro()
            assert(l2.LT.macros[15] == false, "two macros of one name, the slot a spell's ID: no text")
            info[15], texts[15], macros = { "macro", 1, "" }, "M1", { { "M1", 1, "/m1" }, { "M2", 2, "/m2" } }

            -- the press: only the button's ID changes, no Apply in between
            O.Apply()
            local b = pad3
            assert(b, "Apply bound no wand button")
            local self = { GetAttribute = function(_, k) return b:GetAttribute(k) end,
                SetAttribute = function(_, k, v) b:SetAttribute(k, v) end,
                GetFrameRef = function(_, n) return refs[n] end }
            local function Press()
                b:SetAttribute("macrotext", nil)
                local fn = assert(loadstring(snippet))
                -- (the secure environment: self and down are its globals)
                setfenv(fn, setmetatable({ self = self, down = b:GetAttribute("ic-down"),
                    GetGamePadState = _G.GetGamePadState }, { __index = _G }))
                fn()
                return b:GetAttribute("macrotext")
            end
            id = 15
            assert(Press() == "/m1", "page 1 runs its macro: " .. tostring(Press()))
            id = 25
            assert(Press() == "/m2", "page 2 runs its macro: " .. tostring(Press()))
            id = 35
            assert(Press() == "/click LeftBtn LeftButton true", "page 3 (a spell) clicks the button: " .. tostring(Press()))
            held = false
            assert(Press() == "/startattack [@target,harm,nodead]", "no trigger held: the single press's text")
            held = true
            -- a slot that lost its macro leaves no old text
            id, info[15] = 15, { "spell", 5, "spell" }
            O.Apply()
            assert(b:GetAttribute("ic-macro-LT-15") == nil, "an old macro text stayed")
            assert(Press() == "/click LeftBtn LeftButton true", "a slot without a macro clicks: " .. tostring(Press()))
        end)
        for _, k in ipairs(names) do _G[k] = saved[k] end
        C_GamePad, IF.Binds.KeyOf, IF.Binds.InGame, IF.Binds.PadOverrides = gamePad, kb, ib, apply
        IF.InCombat, IF.db.squareAttack = combat, square
        if not ok then error(e, 0) end
    end },
    -- (S-148: the one secret test every module uses)
    { name = "core: IF.Secret", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not IF then return end
        local SECRET = {}
        local was = rawget(_G, "issecretvalue")
        local ok, e = pcall(function()
            _G.issecretvalue = function(v) return v == SECRET end
            assert(IF.Secret(SECRET) == true, "a secret value is secret")
            assert(IF.Secret(5) == false and IF.Secret("x") == false, "plain values are not")
            _G.issecretvalue = nil
            assert(IF.Secret(SECRET) == false, "without the game's function nothing is secret")
            -- (the stand-in's globals answer a missing name with a stub: a non-function is the bare case)
            _G.issecretvalue = "none"
            assert(IF.Secret(SECRET) == false, "a non-function issecretvalue is never called")
        end)
        _G.issecretvalue = was
        if not ok then error(e, 0) end
    end },
    -- (S-373: characters by their full name: namesakes keep their own entries, the old "-Olaaf" entry is renamed at login, AltSkills counts a namesake as a twink)
    { name = "characters by full name", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.GameData and IF.Ledger) then return end
        local GD, L = IF.GameData, IF.Ledger
        local wasName, wasFull, wasLedger, wasSkills = UnitName, GetUnitName, IF.db.ledger, IF.db.charSkills
        local ok, e = pcall(function()
            local faction = UnitFactionGroup("player")
            local full = "Olaaf Faalo"
            UnitName = function() return "Olaaf" end
            GetUnitName = function() return full end
            -- (the entry and the booking index of the update's first name)
            IF.db.ledger = { chars = { "Realm-Olaaf" }, e = {}, d = {}, bal = {} }
            IF.db.charSkills = { ["Realm-Olaaf"] = { realm = "Realm", faction = faction, name = "Olaaf", seen = time() } }
            GD.Rename()
            local skills = IF.db.charSkills
            assert(skills["Realm-Olaaf"] == nil and skills["Realm-Olaaf Faalo"] and skills["Realm-Olaaf Faalo"].name == "Olaaf", "the old entry is renamed")
            assert(IF.db.ledger.chars[1] == "Realm-Olaaf Faalo" and #IF.db.ledger.chars == 1, "the booking index keeps its character")
            GD.RecordSkills()
            assert(L.Me() == 1 and #IF.db.ledger.chars == 1, "no second ledger character after login")
            local n = 0
            for _ in pairs(skills) do n = n + 1 end
            assert(n == 1, "no second charSkills entry after login: " .. n)
            -- (a second Olaaf: his own entry and his own index)
            full = "Olaaf Smith"
            GD.RecordSkills()
            assert(skills["Realm-Olaaf Smith"] and skills["Realm-Olaaf Faalo"], "namesakes, two entries")
            assert(L.Me() == 2 and #IF.db.ledger.chars == 2, "namesakes, two ledger characters")
            local alts = GD.AltSkills()
            assert(#alts == 1 and alts[1].full == "Olaaf Faalo", "the namesake counts as a twink: " .. #alts)
        end)
        UnitName, GetUnitName, IF.db.ledger, IF.db.charSkills = wasName, wasFull, wasLedger, wasSkills
        if not ok then error(e, 0) end
    end },
    -- (S-229: bookings over days and characters sum up the same before and after compaction)
    { name = "ledger: sums", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Ledger) then return end
        local L = IF.Ledger
        local wasTime, wasName, wasLedger = time, UnitName, IF.db.ledger
        IF.db.ledger = nil
        local ok, e = pcall(function()
            local b, DAY = os.time({ year = 2026, month = 6, day = 10, hour = 12 }), 86400
            local now, who = b, "Anna"
            time = function(t) if t then return os.time(t) end return now end
            UnitName = function() return who end
            local function Book(at, name, ...) now, who = at, name; L.Book(...) end
            Book(b, "Anna", "sell", 100, 5, 1)
            Book(b, "Bob", "sell", 50, 6, 1)
            Book(b + DAY, "Anna", "repair", -30)
            Book(b + DAY + 5, "Anna", "coin", 3, 100)
            Book(b + 2 * DAY, "Anna", "coin", 7, 100)
            Book(b + 2 * DAY + 60, "Bob", "coin", 10, 100)
            Book(b + 2 * DAY + 90, "Bob", "coin", 5, 100)
            local db = IF.db.ledger
            assert(#db.e == 6, "two coins of a day, character and zone are one entry: " .. #db.e)
            local from, to = b - 43200, b + 3 * DAY
            local function Flat(by, filter)
                local out = {}
                for k, g in pairs(L.Sum(from, to, filter, by)) do out[#out + 1] = tostring(k) .. "=" .. g.amount .. "/" .. g.qty end
                table.sort(out)
                return table.concat(out, " ")
            end
            -- (the second day's sum starts at this midnight: a range ending there leaves it out)
            local m = date("*t", b + DAY)
            local midnight1 = os.time({ year = m.year, month = m.month, day = m.day, hour = 0 })
            local function Snapshot()
                return table.concat({ Flat(), Flat("src"), Flat("item"), Flat("char"), Flat("day"),
                    Flat("src", { char = "Realm-Bob" }), Flat("day", { src = "coin" }), Flat("char", { item = 100 }),
                    tostring(L.Sum(from, midnight1).all.amount) }, " | ")
            end
            local day = function(n) return date("%Y-%m-%d", b + n * DAY) end
            assert(Flat() == "all=145/2", Flat())
            assert(Flat("src") == "coin=25/0 repair=-30/0 sell=150/2", Flat("src"))
            assert(Flat("item") == "0=-30/0 100=25/0 5=100/1 6=50/1", Flat("item"))
            assert(Flat("char") == "Realm-Anna=80/1 Realm-Bob=65/1", Flat("char"))
            assert(Flat("day") == day(0) .. "=150/2 " .. day(1) .. "=-27/0 " .. day(2) .. "=22/0", Flat("day"))
            assert(Flat("src", { char = "Realm-Bob" }) == "coin=15/0 sell=50/1", Flat("src", { char = "Realm-Bob" }))
            assert(L.Sum(b, b + DAY, nil, nil).all.amount == 150 and not L.Sum(b + DAY, b + DAY).all, "range end is open")
            assert(L.Sum(from, midnight1).all.amount == 150, "a day sum at the range end is out")
            local before = Snapshot()
            L.Compact(b + 91 * DAY + DAY / 2)
            assert(#db.e == 2 and #db.d > 0, "compaction moved the old ones: " .. #db.e)
            assert(Snapshot() == before, "sums changed by compaction:\n" .. before .. "\n" .. Snapshot())
            L.Compact(b + 91 * DAY + DAY / 2)
            assert(Snapshot() == before, "second compaction changed sums")
            -- (a buyback books a negative qty; compaction keeps it)
            IF.db.ledger = nil
            Book(b, "Anna", "sell", -40, 7, -2)
            L.Compact(b + 91 * DAY)
            assert(#IF.db.ledger.e == 0 and L.Sum(b - DAY, b + DAY).all.qty == -2, "compaction dropped a buyback's qty")
            -- (a sale between two coins of one day, character and zone: still one coin entry)
            IF.db.ledger = nil
            Book(b, "Cara", "coin", 3, 100)
            Book(b + 10, "Cara", "sell", 9, 5, 1)
            Book(b + 20, "Cara", "coin", 4, 100)
            local n = 0
            for _, s in ipairs(IF.db.ledger.e) do if s:find(";coin;", 1, true) then n = n + 1 end end
            assert(n == 1 and #IF.db.ledger.e == 2, "coin, sale, coin: " .. n .. " coin entries")
            -- (a read for an unknown character adds none to the saved data)
            assert(next(L.Sum(0, b + DAY, { char = "Realm-Nobody" })) == nil and #IF.db.ledger.chars == 1, "a read added a character")
        end)
        time, UnitName, IF.db.ledger = wasTime, wasName, wasLedger
        if not ok then error(e, 0) end
    end },
    -- (S-236: the removed Journal's data is cleared at login and its action opens the Diary, values only)
    { name = "core: the removed Journal's data and slots", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.charDB) then return end
        local db, char = IF.db, IF.charDB
        local saved = { db.journal, char.journal, db.ledger, char.diary, char.damage, db.panelSlots, db.diary, char.touch }
        local ok, e = pcall(function()
            db.journal, char.journal = { fights = true }, { days = {} }
            db.ledger = { chars = {}, e = {}, d = {}, bal = {}, imported = { x = true } }
            char.diary, char.damage = { v = 1, d = {}, imported = true }, { f = {}, s = {}, imported = true }
            db.panelSlots = { "journal", "wiki" }
            local mine = { kept = true }
            db.diary = mine
            char.touch = { layers = { RT = { upleft = "journal" } } }
            fire("PLAYER_LOGIN")
            assert(db.journal == nil and char.journal == nil, "the Journal's settings or days are still there")
            assert(db.ledger.imported == nil, "ledger.imported is still there")
            assert(char.diary.imported == nil and char.damage.imported == nil, "diary or damage imported is still there")
            assert(char.touch.layers.RT.upleft == "diary", "the corner: " .. tostring(char.touch.layers.RT.upleft))
            assert(db.panelSlots[1] == "diary" and db.panelSlots[2] == "wiki", "the slots: " .. tostring(db.panelSlots[1]))
            assert(db.diary == mine and mine.kept and next(mine, "kept") == nil, "the Diary's settings were touched")
        end)
        db.journal, char.journal, db.ledger, char.diary, char.damage, db.panelSlots, db.diary, char.touch = unpack(saved, 1, 8)
        if not ok then error(e, 0) end
    end },
    -- (S-106: a removed binding's old presses go on as its action at login, where the press is free)
    { name = "binds: a removed binding's presses become its action at login", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.db and IF.Override and IF.Finances and IF.Loot and IF.Damage) then return end
        local db, char, O = IF.db, IF.charDB, IF.Override
        local saved = { char.keyBinds, db.financesKey, db.lootKey, db.damageKey, char.overrides, char.keyActions }
        local ok, e = pcall(function()
            char.keyBinds = { loot = "F9", finances = "F8" }
            db.financesKey, db.lootKey, db.damageKey = "PADDLEFT", "PADRSTICK", "PADDUP"
            char.overrides, char.keyActions = { PADDUP = "wiki" }, { F8 = "wiki" }
            fire("PLAYER_LOGIN")
            assert(O.Settings().PADDLEFT == "finances", "the pad press: " .. tostring(O.Settings().PADDLEFT))
            assert(O.KeySettings().F9 == "loot", "the key: " .. tostring(O.KeySettings().F9))
            assert(O.Settings().PADRSTICK == nil, "a press the core refuses took an action")
            assert(O.Settings().PADDUP == "wiki", "a pad press that has an action lost it")
            assert(O.KeySettings().F8 == "wiki", "a key that has an action lost it")
            assert(db.financesKey == nil and db.lootKey == nil and db.damageKey == nil, "the old pad values are still there")
            assert(char.keyBinds.loot == nil and char.keyBinds.finances == nil, "the old keyboard values are still there")
        end)
        char.keyBinds, db.financesKey, db.lootKey, db.damageKey, char.overrides, char.keyActions = unpack(saved, 1, 6)
        if not ok then error(e, 0) end
    end },
    { name = "binds: each character has its own keys and presses", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.charDB and IF.Override) then return end
        local db, O, B = IF.db, IF.Override, IF.Binds
        local wasChar, book, info = IF.charDB, IF.GetSpellbookSpells, IF.SpellInfo
        local saved = { db.keyBinds, db.overrides, db.keyActions }
        local paladin, warlock = {}, { keyActions = { E = "bags" } }
        local function Login(char, spell)
            IF.GetSpellbookSpells = function() return { { name = spell, ranks = {} } } end
            _G.ImprovedForeverCharDB = char
            fire("PLAYER_LOGIN")
        end
        local ok, e = pcall(function()
            IF.SpellInfo = function(id) return ({ "Holy Light", "Holy Light", "Shadow Bolt" })[id] end
            -- What the account shared: a spell goes to who knows it (any rank), the rest to the first login
            db.keyBinds = { someBinding = "F7" }
            db.keyActions = { Q = "spell:1", R = "spell:2:rank", E = "spell:3", F = "wiki" }
            db.overrides = { PADDUP = "spell:1" }
            Login(warlock, "Shadow Bolt")
            local keys = O.KeySettings()
            assert(keys.Q == nil and keys.R == nil and O.Get("PADDUP") == nil, "the warlock got the paladin's spells")
            assert(keys.E == "bags" and keys.F == "wiki", "the warlock's keys: " .. tostring(keys.E) .. " / " .. tostring(keys.F))
            assert(warlock.keyBinds.someBinding == "F7" and db.keyBinds == nil, "the bindings' keys didn't move")
            Login(paladin, "Holy Light")
            keys = O.KeySettings()
            assert(keys.Q == "spell:1" and keys.R == "spell:2:rank" and O.Get("PADDUP") == "spell:1", "the paladin lost a spell")
            assert(keys.E == nil and keys.F == nil, "the paladin got the warlock's keys")
            assert(db.keyActions == nil and db.overrides == nil, "the shared presses are still there")
            -- Set on one, not on the other
            O.SetKey("F6", "spell:1")
            local def = B.All()[1]
            for _, d in ipairs(B.All()) do if B.TakesKey(d) then def = d end end
            if B.TakesKey(def) then B.SetKey(def.id, "F5") end
            Login(warlock, "Shadow Bolt")
            assert(O.KeyAction("F6") == nil and #B.KeyBound("F5") == 0, "a key set on one character is on the other")
        end)
        IF.GetSpellbookSpells, IF.SpellInfo = book, info
        db.keyBinds, db.overrides, db.keyActions = nil, nil, nil
        _G.ImprovedForeverCharDB = wasChar
        fire("PLAYER_LOGIN")
        db.keyBinds, db.overrides, db.keyActions = unpack(saved, 1, 3)
        if not ok then error(e, 0) end
    end },
    { name = "touchpad: each character has its own corners", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.charDB and IF.Touch) then return end
        local db, T = IF.db, IF.Touch
        local wasChar, book, info = IF.charDB, IF.GetSpellbookSpells, IF.SpellInfo
        local saved = { db.touch, db.cornerKeys, db.touchCursor }
        local paladin, warlock = {}, {}
        local function Login(char, spell)
            IF.GetSpellbookSpells = function() return { { name = spell, ranks = {} } } end
            _G.ImprovedForeverCharDB = char
            fire("PLAYER_LOGIN")
        end
        local ok, e = pcall(function()
            IF.SpellInfo = function(id) return ({ "Holy Light", "Shadow Bolt" })[id] end
            db.touch = { quarters = true, upleftMoved = true, doublesReset = 2, cornerKeys = true,
                regions = { upleft = "wiki", downright = "spell:1" }, doubles = { upleft = "spell:1" },
                layers = { LB = { upleft = "spell:1", upright = "spell:2", downleft = "wiki" } } }
            Login(warlock, "Shadow Bolt")
            local mine = T.GetSettings()
            assert(mine.regions.upleft == "wiki" and mine.layers.LB.downleft == "wiki", "the warlock lost a window")
            assert(mine.layers.LB.upright == "spell:2", "the warlock lost its own spell")
            assert(mine.regions.downright ~= "spell:1" and mine.doubles.upleft == nil and mine.layers.LB.upleft == nil,
                "the warlock got the paladin's spells")
            T.SetAction("upleft", "bags")
            assert(db.cornerKeys == true and T.HasCorners(), "the Steam Input switch isn't the account's")
            db.cornerKeys = nil
            Login(paladin, "Holy Light")
            mine = T.GetSettings()
            assert(mine.regions.upleft == "wiki", "a corner set on one character is on the other")
            assert(mine.regions.downright == "spell:1" and mine.doubles.upleft == "spell:1"
                and mine.layers.LB.upleft == "spell:1", "the paladin lost a spell")
            assert(db.cornerKeys == nil, "the Steam Input switch came back on")
            Login(warlock, "Shadow Bolt")
            assert(T.GetSettings().regions.upleft == "bags", "the warlock's own corner was overwritten")
            -- A reset stays one: the account's corners don't come back at the next login
            assert(IF.Binds.ResetAll(), "the reset didn't run")
            Login(warlock, "Shadow Bolt")
            assert(T.GetSettings().regions.upleft == "character", "after a reset: " .. tostring(T.GetSettings().regions.upleft))
            assert(paladin.touch.regions.upleft == "wiki", "the reset reached the other character")
        end)
        IF.GetSpellbookSpells, IF.SpellInfo = book, info
        db.touch, db.cornerKeys, db.touchCursor = nil, nil, nil
        _G.ImprovedForeverCharDB = wasChar
        fire("PLAYER_LOGIN")
        db.touch, db.cornerKeys, db.touchCursor = unpack(saved, 1, 3)
        if not ok then error(e, 0) end
    end },
    -- (S-229: the purse against the booked; a difference is booked as unknown)
    { name = "ledger: balance", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Ledger) then return end
        local L = IF.Ledger
        local wasMoney, wasLedger = GetMoney, IF.db.ledger
        IF.db.ledger = nil
        local ok, e = pcall(function()
            local money = 1000
            rawset(_G, "GetMoney", function() return money end)
            local function Unknown()
                local n = 0
                for _, s in ipairs(IF.db.ledger.e) do
                    if s:find(";unknown;", 1, true) then n = n + tonumber(s:match(";unknown;(-?%d+);")) end
                end
                return n, #IF.db.ledger.e
            end
            L.Reconcile()
            assert(IF.db.ledger.bal[1] == 1000 and select(2, Unknown()) == 0, "first reconcile only sets the balance")
            L.Book("sell", 200)
            money = 1150
            L.Reconcile()
            assert(Unknown() == -50 and IF.db.ledger.bal[1] == 1150, "unknown " .. Unknown())
            L.Reconcile()
            assert(select(2, Unknown()) == 2, "second reconcile books nothing")
            money = 1400
            L.Reconcile()
            assert(Unknown() == 200 and IF.db.ledger.bal[1] == 1400, "login difference booked: " .. Unknown())
        end)
        rawset(_G, "GetMoney", wasMoney)
        IF.db.ledger = wasLedger
        if not ok then error(e, 0) end
    end },
    -- (S-229: the wait outlasts a late claim, a new booking re-arms it, an old timer does nothing, a reload keeps the pending)
    { name = "ledger: window", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Ledger) then return end
        local L = IF.Ledger
        local wasMoney, wasLedger, wasAfter = GetMoney, IF.db.ledger, C_Timer.After
        IF.db.ledger = nil
        local ok, e = pcall(function()
            local money, timers = 1000, {}
            rawset(_G, "GetMoney", function() return money end)
            C_Timer.After = function(delay, fn) timers[#timers + 1] = { delay = delay, fn = fn } end
            local onMoney
            for _, f in ipairs(frames) do
                local fn = f.__scripts.OnEvent
                if f.__events.PLAYER_MONEY and fn and Up(fn, "moneyToken", 0) then onMoney = { f, fn } end
            end
            assert(onMoney, "the ledger listens to PLAYER_MONEY")
            local login
            for _, cb in ipairs(Up(IF.OnLogin, "loginCallbacks", 0)) do
                if Up(cb, "L", 0) == L then login = cb end
            end
            assert(login, "the ledger's login callback")
            local function Unknown()
                local n = 0
                for _, s in ipairs(IF.db.ledger.e) do
                    if s:find(";unknown;", 1, true) then n = n + tonumber(s:match(";unknown;(-?%d+);")) end
                end
                return n
            end
            login()
            assert(IF.db.ledger.bal[1] == 1000, "login sets the balance")
            onMoney[2](onMoney[1], "PLAYER_MONEY")
            assert(#timers == 1 and timers[1].delay > 3, "money change waits longer than a claim window (3 s)")
            L.Book("sell", 200)
            assert(#timers == 2, "a booking re-arms the wait")
            money = 1150
            timers[1].fn()
            assert(Unknown() == 0 and IF.db.ledger.pend[1] == 200, "an old timer does nothing")
            -- (reload inside the window: the saved pending is what the login reconcile reads)
            money = 1200
            login()
            assert(Unknown() == 0 and IF.db.ledger.bal[1] == 1200, "a reload keeps the pending: unknown " .. Unknown())
            L.Book("sell", 100)
            money = 1300
            timers[#timers].fn()
            assert(Unknown() == 0 and IF.db.ledger.pend[1] == 0, "the last timer reconciles")
        end)
        rawset(_G, "GetMoney", wasMoney)
        C_Timer.After = wasAfter
        IF.db.ledger = wasLedger
        if not ok then error(e, 0) end
    end },
    -- (S-230: loot, quest and vendor money is booked under its source with item and quantity)
    { name = "ledger sources: loot, quest, vendor", fn = function()
        LedgerRig(function(r)
            local function Is(want) local got = r.Flat(); assert(got == want, "want '" .. want .. "' got '" .. got .. "'"); r.Clear(); r.Drain() end
            r.Move(10030); r.Fire("CHAT_MSG_MONEY")
            Is("coin;30;12;")
            r.zone = 13
            r.Fire("CHAT_MSG_MONEY"); r.Move(10050)
            Is("coin;20;13;")
            r.Fire("QUEST_TURNED_IN", 1, 100, 500); r.Move(10550)
            Is("quest;500;;")
            r.Fire("MERCHANT_SHOW")
            r.bagItem, r.sellPrice = { itemID = 25, stackCount = 3 }, 7
            r.Hook("UseContainerItem", 0, 1); r.Move(10571)
            Is("sell;21;25;3")
            r.Move(10580)
            Is("sell;9;;")
            r.buybackPrice, r.buybackQty = 40, 2
            r.Hook("BuybackItem", 1); r.Move(10540)
            Is("sell;-40;25;-2")
            r.merchantItem, r.merchantPrice = 77, 5
            r.Hook("BuyMerchantItem", 3, 3); r.Move(10525)
            Is("buy;-15;77;3")
            r.repairCost = 60
            r.Hook("RepairAllItems", false); r.Move(10465)
            Is("repair;-60;;")
            -- (paid by the guild bank: no hint left over to call a later purchase a repair)
            r.Hook("RepairAllItems", true); r.Move(10405)
            Is("buy;-60;;")
            r.repairMode = true
            r.Move(10380)
            Is("repair;-25;;")
            -- (an item the vendor won't buy leaves no hint: the next sale is the window's)
            r.sellPrice, r.repairMode = 0, nil
            r.Hook("UseContainerItem", 0, 1); r.Move(10392)
            Is("sell;12;;")
        end)
    end },
    -- (S-230: training, flight, auction window, guild bank and barber)
    { name = "ledger sources: services", fn = function()
        LedgerRig(function(r)
            local function Is(want) local got = r.Flat(); assert(got == want, "want '" .. want .. "' got '" .. got .. "'"); r.Clear(); r.Drain() end
            r.Fire("TRAINER_SHOW"); r.Move(9900)
            Is("training;-100;;")
            r.Fire("TRAINER_CLOSED")
            r.taxiCost = 44
            r.Hook("TakeTaxiNode", 2); r.Move(9856)
            Is("flight;-44;;")
            -- (the money first, the call after it)
            r.Move(9812); r.Hook("TakeTaxiNode", 2)
            Is("flight;-44;;")
            r.Fire("TAXIMAP_OPENED"); r.Move(9768)
            Is("flight;-44;;")
            r.Fire("TAXIMAP_CLOSED")
            r.Fire("AUCTION_HOUSE_SHOW"); r.Move(10068)
            Is("auction;300;;")
            r.Fire("AUCTION_HOUSE_CLOSED")
            r.Hook("DepositGuildBankMoney", 500); r.Move(9568)
            Is("guildbank;-500;;")
            r.Hook("WithdrawGuildBankMoney", 200); r.Move(9768)
            Is("guildbank;200;;")
            r.barberCost = 150
            r.Hook("ApplyCustomizationChoices"); r.Move(9618)
            Is("barber;-150;;")
        end)
    end },
    -- (S-230: letters, cash on delivery, sent letters and trades; money between our own characters is transfer)
    { name = "ledger sources: mail and trade", fn = function()
        LedgerRig(function(r)
            local function Is(want) local got = r.Flat(); assert(got == want, "want '" .. want .. "' got '" .. got .. "'"); r.Clear(); r.Drain() end
            r.letters = { { sender = "Bob", money = 80 }, { sender = "Alt", money = 90 }, { sender = "Alt-Realm", money = 5 },
                { sender = "Bob", money = 300, invoice = { "seller", "Widget", "Bob", 300, 300, 0, 0, 0, 0, 0, 1 } }, { sender = "Bob", cod = 55 } }
            r.Hook("TakeInboxMoney", 1); r.Move(10080)
            Is("mail;80;;")
            r.Hook("TakeInboxMoney", 2); r.Move(10170)
            Is("transfer;90;;")
            r.Hook("AutoLootMailItem", 3); r.Move(10175)
            Is("transfer;5;;")
            r.Hook("TakeInboxMoney", 4); r.Move(10475)
            Is("ahsale;300;;")
            r.Hook("TakeInboxItem", 5, 1); r.Move(10420)
            Is("mail;-55;99;2")
            r.postage, r.gold = 30, 200
            r.Hook("SendMail", "Bob"); r.Move(10190)
            Is("mail;-30;; mail;-200;;")
            r.Hook("SendMail", "Alt"); r.Move(9960)
            Is("mail;-30;; transfer;-200;;")
            -- (a twink with a surname is ours, a stranger with his first name is not: letter, sent letter and trade)
            r.Hook("SendMail", "Twin Smith"); r.Move(9730)
            Is("mail;-30;; transfer;-200;;")
            r.Hook("SendMail", "Twin Jones"); r.Move(9500)
            Is("mail;-30;; mail;-200;;")
            r.letters = { { sender = "Twin Smith", money = 200 }, { sender = "Twin Smith-Realm", money = 30 }, { sender = "Twin Jones", money = 230 } }
            r.Hook("TakeInboxMoney", 1); r.Move(9700)
            Is("transfer;200;;")
            r.Hook("TakeInboxMoney", 2); r.Move(9730)
            Is("transfer;30;;")
            r.Hook("TakeInboxMoney", 3); r.Move(9960)
            Is("mail;230;;")
            r.npc, r.tradeMine = "Twin Smith", 50
            r.Fire("TRADE_SHOW"); r.Fire("TRADE_ACCEPT_UPDATE"); r.Fire("UI_INFO_MESSAGE", 1, "Trade complete."); r.Move(9910)
            Is("transfer;-50;;")
            r.npc = "Twin Jones"
            r.Fire("TRADE_SHOW"); r.Fire("TRADE_ACCEPT_UPDATE"); r.Fire("UI_INFO_MESSAGE", 1, "Trade complete."); r.Move(9860)
            Is("trade;-50;;")
            r.Move(9960); r.Clear(); r.Drain()
            r.npc, r.tradeMine = "Bob", 100
            r.Fire("TRADE_SHOW"); r.Fire("TRADE_ACCEPT_UPDATE"); r.Fire("UI_INFO_MESSAGE", 1, "Trade complete."); r.Move(9860)
            Is("trade;-100;;")
            r.npc, r.tradeMine, r.tradeTheirs = "Alt", 0, 250
            r.Fire("TRADE_SHOW"); r.Fire("TRADE_ACCEPT_UPDATE"); r.Fire("UI_INFO_MESSAGE", 1, "Trade complete."); r.Move(10110)
            Is("transfer;250;;")
        end)
    end },
    -- (S-231: a posted auction ends in exactly one outcome; partial sales count with their quantity; house on every booking)
    { name = "ledger sources: auctions", fn = function()
        LedgerRig(function(r)
            local IF = rawget(_G, "ImprovedForever")
            local L = IF.Ledger
            local H = 3600
            local function Case()
                r.Fire("AUCTION_HOUSE_CLOSED"); r.Fire("MAIL_CLOSED")
                r.Clear(); r.Drain()
                r.time, r.owned, r.letters, r.faction = 1700000000, {}, {}, nil
                r.itemNames = { [77] = "Widget" }
            end
            local function Open() r.Fire("AUCTION_HOUSE_SHOW") end
            local function Mail() r.Fire("MAIL_SHOW"); r.Fire("MAIL_INBOX_UPDATE"); r.Fire("MAIL_CLOSED") end
            local function Money(d) r.Move(r.money + d) end
            local function Post(id, qty, unit, deposit)
                r.deposit = deposit
                r.Hook("PostCommodity", 77, 2, qty, unit)
                Money(-deposit)
                r.Fire("AUCTION_HOUSE_AUCTION_CREATED", id)
            end
            local function Letter(count, bid, deposit, cut, take)
                r.letters = { { sender = "Ah", money = bid + deposit - cut,
                    invoice = { "seller", "Widget", "Bob", bid, bid, deposit, cut, 0, 0, 0, count } } }
                if take then r.Hook("TakeInboxMoney", 1); Money(bid + deposit - cut) end
            end
            local function Open_() return next(L.Auctions()) end
            local function Want(want)
                local got = r.Flat()
                assert(got == want, "want '" .. want .. "' got '" .. got .. "'")
            end
            local DEP = "ahdeposit;-20;77;20;A"
            local SALE = " ahsale;1000;77;20;A ahcut;-50;77;20;A ahrefund;20;77;20;A"
            -- (sold while offline: the letter alone books it, a later owned list adds nothing)
            Case(); Post(1, 20, 50, 20); Letter(20, 1000, 20, 50, true)
            Open(); r.time = r.time + 9 * H; r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP .. SALE)
            assert(not Open_(), "the sold auction is still open")
            -- (gone from the list before its end: no booking, the letter later)
            Case(); Post(1, 20, 50, 20); Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP); assert(Open_(), "a sold auction waits for its letter")
            Letter(20, 1000, 20, 50, true)
            Want(DEP .. SALE); assert(not Open_(), "the letter ends it")
            -- (gone after its end, its invoice in the inbox: not expired)
            Case(); Post(1, 20, 50, 20); r.time = r.time + 9 * H
            Letter(20, 1000, 20, 50); r.Fire("MAIL_INBOX_UPDATE")
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP); assert(Open_(), "an auction with a letter waiting must not expire")
            r.Hook("TakeInboxMoney", 1); Money(970)
            Want(DEP .. SALE); assert(not Open_())
            -- (listed as Sold: it waits for its letter, even after its end)
            Case(); Post(1, 20, 50, 20); r.time = r.time + 9 * H
            r.owned = { { auctionID = 1, status = Enum.AuctionStatus and Enum.AuctionStatus.Sold or 1 } }
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP); assert(Open_())
            -- (gone after its end, nothing sold: expired once)
            Case(); Post(1, 20, 50, 20); r.time = r.time + 9 * H
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED"); r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP); assert(Open_(), "the mailbox decides")
            Mail(); Mail()
            Want(DEP .. " ahexpired;0;77;20;A"); assert(not Open_())
            -- (sold unseen, the AH visited before the mailbox: no expiry, the letter books the sale with item and house)
            Case(); Post(1, 20, 50, 20); r.time = r.time + 9 * H
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Letter(20, 1000, 20, 50); Mail()
            Want(DEP); r.Hook("TakeInboxMoney", 1); Money(970)
            Want(DEP .. SALE); assert(not Open_())
            -- (the same, the item's name no longer cached: the name it was posted under matches the letter)
            Case(); Post(1, 20, 50, 20); r.itemNames = {}; r.time = r.time + 9 * H
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Letter(20, 1000, 20, 50); Mail()
            Want(DEP); r.Hook("TakeInboxMoney", 1); Money(970)
            Want(DEP .. SALE); assert(not Open_())
            -- (the list omits it once before its end and never shows it again: it still expires)
            Case(); Post(1, 20, 50, 20); Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            r.time = r.time + 9 * H; r.Fire("OWNED_AUCTIONS_UPDATED"); Mail()
            Want(DEP .. " ahexpired;0;77;20;A"); assert(not Open_())
            -- (5 sold, the rest lapsed, the AH visited before the mailbox: the rest still expires)
            Case(); Post(1, 20, 50, 20); r.time = r.time + 9 * H
            Open(); r.Fire("OWNED_AUCTIONS_UPDATED")
            Letter(5, 250, 0, 12); Mail(); r.Hook("TakeInboxMoney", 1); Money(238)
            r.letters = {}; Mail()
            Want(DEP .. " ahsale;250;77;5;A ahcut;-12;77;5;A ahexpired;0;77;15;A"); assert(not Open_())
            -- (two identical auctions sold, letters not taken: each ends in one outcome)
            Case(); Post(1, 20, 50, 20); Post(2, 20, 50, 20); r.time = r.time + 9 * H
            local inv = { "seller", "Widget", "Bob", 1000, 1000, 20, 50, 0, 0, 0, 20 }
            r.letters = { { sender = "Ah", money = 970, invoice = inv }, { sender = "Ah", money = 970, invoice = inv } }
            Mail(); Open(); r.Fire("OWNED_AUCTIONS_UPDATED"); Mail()
            assert(not r.Flat():find("ahexpired", 1, true), "expired: " .. r.Flat())
            r.Hook("TakeInboxMoney", 1); Money(970); r.letters = { r.letters[2] }
            r.Hook("TakeInboxMoney", 1); Money(970)
            assert(not Open_(), "both auctions ended"); assert(not r.Flat():find("ahexpired", 1, true))
            assert(not r.Flat():find("ahsale;1000;;", 1, true), "an unmatched sale: " .. r.Flat())
            -- (still listed up: nothing happens)
            Case(); Post(1, 20, 50, 20); r.owned = { { auctionID = 1, status = 0 } }
            Open(); r.time = r.time + 9 * H; r.Fire("OWNED_AUCTIONS_UPDATED")
            Want(DEP); assert(Open_())
            -- (cancel: free, and with a cost)
            Case(); Post(1, 20, 50, 20); r.cancelCost = 0
            r.Hook("CancelAuction", 1); r.Fire("AUCTION_CANCELED", 1)
            Want(DEP .. " ahcancel;0;77;20;A"); assert(not Open_())
            Case(); Post(1, 20, 50, 20); r.cancelCost = 5
            r.Hook("CancelAuction", 1); Money(-5); r.Fire("AUCTION_CANCELED", 1)
            Want(DEP .. " ahcancel;-5;77;20;A"); assert(not Open_())
            r.cancelCost = 0
            -- (canceled without the player's call: a sale, its letter books it)
            Case(); Post(1, 20, 50, 20); r.Fire("AUCTION_CANCELED", 1)
            Want(DEP); assert(L.OpenAuctions()[1].state == 1, "marked as sold")
            Letter(20, 1000, 20, 50, true)
            Want(DEP .. SALE); assert(not Open_())
            -- (two identical auctions, the second sold: the letter ends that one, the first is still open)
            Case(); Post(1, 20, 50, 20); Post(2, 20, 50, 20); r.Fire("AUCTION_CANCELED", 2)
            Letter(20, 1000, 20, 50, true)
            assert(L.Auctions()[1] and not L.Auctions()[2], "the letter ended the auction that is still open")
            -- (marked as sold, but no letter a day after its end: expired. Its letter still there or on its way: not)
            Case(); Post(1, 20, 50, 20); r.Fire("AUCTION_CANCELED", 1); r.time = r.time + 9 * H; Mail()
            Want(DEP); assert(Open_(), "the letter may be on its way")
            r.time = r.time + 24 * H; Letter(20, 1000, 20, 50); Mail()
            Want(DEP); assert(Open_(), "its letter is in the inbox")
            r.letters = {}; Mail(); Mail()
            Want(DEP .. " ahexpired;0;77;20;A"); assert(not Open_())
            -- (partial sales: 5 of 20, then the other 15)
            Case(); Post(1, 20, 50, 20); Letter(5, 250, 0, 12, true)
            Want(DEP .. " ahsale;250;77;5;A ahcut;-12;77;5;A")
            assert(L.Auctions()[1]:find(";15;", 1, true), "15 left: " .. tostring(L.Auctions()[1]))
            -- (a letter that gives no deposit back leaves the stored deposit alone)
            assert(L.Auctions()[1]:find(";15;50;20;", 1, true), "deposit kept: " .. tostring(L.Auctions()[1]))
            Letter(15, 750, 0, 38, true)
            assert(not Open_(), "all sold")
            assert(r.Flat():find("ahsale;750;77;15;A", 1, true))
            -- (a letter that gives 5 back lowers the stored deposit by those 5)
            Case(); Post(1, 20, 50, 20); Letter(5, 250, 5, 12, true)
            assert(L.Auctions()[1]:find(";15;50;15;", 1, true), "deposit follows the refund: " .. tostring(L.Auctions()[1]))
            -- (5 sold, the rest expires)
            Case(); Post(1, 20, 50, 20); Letter(5, 250, 0, 12); Mail(); r.Hook("TakeInboxMoney", 1); Money(238)
            r.letters = {}
            r.time = r.time + 9 * H; Open(); r.Fire("OWNED_AUCTIONS_UPDATED"); Mail()
            Want(DEP .. " ahsale;250;77;5;A ahcut;-12;77;5;A ahexpired;0;77;15;A"); assert(not Open_())
            -- (buying: a bid, a commodity purchase)
            Case(); r.auctionInfo = { itemKey = { itemID = 88 }, quantity = 1 }
            r.Hook("PlaceBid", 5, 300); Money(-300)
            r.Fire("COMMODITY_PRICE_UPDATED", 10, 400); r.Hook("ConfirmCommoditiesPurchase", 88, 40); Money(-400)
            Want("ahbuy;-300;88;1;A ahbuy;-400;88;40;A")
            -- (a letter of an auction not known: parts without item and house; the purse reconciles)
            Case(); Letter(3, 1000, 20, 50, true)
            Want("ahsale;1000;; ahcut;-50;; ahrefund;20;;")
            L.Reconcile()
            assert(not r.Flat():find("unknown", 1, true), "reconcile booked " .. r.Flat())
            -- (house on every booking, kept apart in sums and in compaction)
            Case(); r.faction = "Neutral"; Post(1, 20, 50, 20); r.faction = nil; Post(2, 20, 50, 20)
            L.Book("buy", -5, 9, 1)
            local function House(h) local s = L.Sum(0, 2000000000, { house = h }).all; return s and s.amount or 0 end
            assert(House("N") == -20 and House("A") == -20, "sums per house")
            L.Compact(r.time + 100 * 86400)
            assert(#IF.db.ledger.e == 0 and House("N") == -20 and House("A") == -20, "house survives compaction")
            for _, s in ipairs(IF.db.ledger.d) do
                if s:find(";buy;", 1, true) then assert(select(2, s:gsub(";", ";")) == 5, "6 fields: " .. s) end
            end
        end)
    end },
    -- (S-230: a hint fits only its sign, amount and age; a claim only within 3 s; the rest is unknown; own transfers cancel)
    { name = "ledger sources: matching", fn = function()
        LedgerRig(function(r)
            local L = rawget(_G, "ImprovedForever").Ledger
            local function Is(want) local got = r.Flat(); assert(got == want, "want '" .. want .. "' got '" .. got .. "'"); r.Clear(); r.Drain() end
            -- (sign: a purchase hint, a gain)
            r.merchantItem, r.merchantPrice = 77, 40
            r.Hook("BuyMerchantItem", 3, 1); r.Move(10040)
            Is("")
            r.Hook("BuyMerchantItem", 3, 1); r.Move(10000)
            Is("buy;-40;77;1")
            -- (amount: a repair of 60 is not one of 50)
            r.repairCost = 60
            r.Hook("RepairAllItems", false); r.Move(9950)
            Is("")
            r.Hook("RepairAllItems", false); r.Move(9890)
            Is("repair;-60;;")
            -- (age)
            r.Hook("BuyMerchantItem", 3, 1); r.now = r.now + 6; r.Move(9850)
            Is("")
            -- (a purchase with no copper price leaves no hint: the single repair after it is booked as a repair)
            r.merchantPrice, r.repairMode = 0, true
            r.Fire("MERCHANT_SHOW")
            r.Hook("BuyMerchantItem", 3, 1); r.Move(9825)
            Is("repair;-25;;")
            r.repairMode = nil
            r.Fire("MERCHANT_CLOSED")
            r.Move(9850); r.Clear(); r.Drain()
            -- (a claim after 3 s books nothing)
            r.Move(9920); r.now = r.now + 4; r.Fire("CHAT_MSG_MONEY")
            assert(r.Flat() == "", "a late claim booked " .. r.Flat())
            r.Drain()
            -- (nothing explains it: the reconcile books it as unknown)
            r.Clear(); r.Drain()
            r.Move(9977)
            assert(r.Flat() == "", "an unexplained movement was booked by the sources: " .. r.Flat())
            L.Reconcile()
            Is("unknown;57;;")
            -- (money between two of our characters sums to 0)
            r.Clear()
            r.letters = { { sender = "Player", money = 200 } }
            r.postage, r.gold = 0, 200
            r.Hook("SendMail", "Alt"); r.Move(9777)
            r.me = "Alt"
            r.Hook("TakeInboxMoney", 1); r.Move(9977)
            local sum = L.Sum(0, 2000000000, { src = "transfer" })
            assert(sum.all and sum.all.amount == 0, "transfers over both characters: " .. (sum.all and sum.all.amount or "none"))
            local by = L.Sum(0, 2000000000, { src = "transfer" }, "char")
            assert(by["Realm-Player"].amount == -200 and by["Realm-Alt"].amount == 200, "transfer per character")
            r.me = "Player"
        end)
    end },
    -- (S-191: a secret cooldown in combat never reaches SetCooldown; a spell's goes through its duration object)
    { name = "wheel: secret cooldowns", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.RingBindAction) then return end
        local show
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnShow
            local refresh = fn and Up(fn, "RefreshVisuals", 4)
            show = refresh and Up(refresh, "ShowCooldown", 0) or show
        end
        if not show then return end
        local SECRET = 4242
        local issecret, getDuration = rawget(_G, "issecretvalue"), C_Spell.GetSpellCooldownDuration
        local getCooldown, getItem = C_Spell.GetSpellCooldown, C_Container.GetItemCooldown
        local calls
        local function cooldown()
            calls = {}
            return { SetCooldown = function() calls[#calls + 1] = "set" end,
                SetCooldownFromDurationObject = function() calls[#calls + 1] = "object" end,
                Show = function() calls[#calls + 1] = "show" end, Hide = function() calls[#calls + 1] = "hide" end }
        end
        local function last() return calls[#calls] end
        local ok, e = pcall(function()
            _G.issecretvalue = function(v) return v == SECRET end
            C_Spell.GetSpellCooldown = function() return { startTime = SECRET, duration = SECRET } end
            C_Spell.GetSpellCooldownDuration = function() return {} end
            local cd = cooldown()
            show(cd, { spellID = 1 })
            assert(calls[1] == "object" and last() == "show", "a secret spell cooldown goes through the duration object")
            for _, c in ipairs(calls) do assert(c ~= "set", "a secret cooldown reached SetCooldown") end
            cd = cooldown()
            C_Spell.GetSpellCooldownDuration = function() error("no") end
            show(cd, { spellID = 1 })
            assert(last() == "hide" and #calls == 1, "an erroring getter hides the swipe")
            cd = cooldown()
            C_Spell.GetSpellCooldownDuration = nil
            show(cd, { spellID = 1 })
            assert(last() == "hide", "a missing API hides the swipe")
            cd = cooldown()
            C_Container.GetItemCooldown = function() return SECRET, SECRET end
            show(cd, { cooldownItem = 7 })
            assert(last() == "hide", "an item with a secret cooldown gets no swipe")
        end)
        _G.issecretvalue, C_Spell.GetSpellCooldownDuration = issecret, getDuration
        C_Spell.GetSpellCooldown, C_Container.GetItemCooldown = getCooldown, getItem
        if not ok then error(e, 0) end
    end },
    -- (S-192: a macro that casts a spell gives that spell's ID; asking GetMacroSpell with it is wrong)
    { name = "macro cooldown: a macro's spell", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        local BT, GB = IN and IN.BuffTimeline, IN and IN.GamepadBar
        local slotName = GB and GB.Apply and Up(GB.Apply, "SlotSpellName", 6)
        if not (BT and BT.SpellOf and slotName) then return end
        local SECRET = 4242
        local g = { "GetActionInfo", "GetMacroSpell", "issecretvalue" }
        local saved, asked, info = {}, {}, nil
        for _, k in ipairs(g) do saved[k] = rawget(_G, k) end
        local getName = C_Spell.GetSpellName
        local ok, e = pcall(function()
            _G.GetActionInfo = function() return unpack(info) end
            _G.GetMacroSpell = function(i) asked[#asked + 1] = i; return 77 end
            _G.issecretvalue = function(v) return v == SECRET end
            C_Spell.GetSpellName = function(id) return "spell" .. id end
            local native = { action = 1 }
            info = { "macro", 133, "spell" }
            assert(BT.SpellOf(1) == 133 and slotName(native) == "spell133", "a macro's spell ID is used as it is")
            assert(#asked == 0, "GetMacroSpell was asked for a macro that casts a spell")
            info = { "macro", 2 }
            assert(BT.SpellOf(1) == 77 and slotName(native) == "spell77", "a plain macro asks GetMacroSpell")
            assert(asked[1] == 2 and asked[2] == 2, "GetMacroSpell gets the macro's index")
            info = { "macro", 133, SECRET }
            assert(BT.SpellOf(1) == nil and slotName(native) == nil, "a secret subtype gives nothing")
        end)
        for _, k in ipairs(g) do _G[k] = saved[k] end
        C_Spell.GetSpellName = getName
        if not ok then error(e, 0) end
    end },
    -- (S-192: a gold "!" at a quest mob's nameplate, asked on the quest events and drawn by a pass)
    { name = "nameplate quest mark", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.Nameplates and IN.Settings) then return end
        local events
        for _, f in ipairs(frames) do
            if f.__events.NAME_PLATE_UNIT_ADDED then events = f end
        end
        local active = events and Up(events.__scripts.OnEvent, "active", 3)
        if not active then return end
        local SECRET = 4242
        local settings = IN.Settings()
        local saved = { settings.nameplateQuestMark, rawget(_G, "issecretvalue"), C_NamePlate, C_QuestLog.UnitIsRelatedToActiveQuest }
        local raidIndex, raidSet = rawget(_G, "GetRaidTargetIndex"), rawget(_G, "SetRaidTargetIconTexture")
        local answer, calls = true, 0
        local function plate(unit)
            fire("NAME_PLATE_UNIT_ADDED", unit)
            return active[unit] and active[unit].ours
        end
        local ok, e = pcall(function()
            _G.issecretvalue = function(v) return v == SECRET end
            _G.C_NamePlate = { GetNamePlateForUnit = function() return Frame() end }
            C_QuestLog.UnitIsRelatedToActiveQuest = function()
                calls = calls + 1
                if answer == "error" then error("no") end
                return answer
            end
            settings.nameplateQuestMark = true
            local p = plate("nameplate1")
            assert(p, "no plate of ours")
            assert(p.quest.__shown, "a related mob shows the mark")
            fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
            answer = false
            p = plate("nameplate1")
            assert(not p.quest.__shown, "a plate from the pool kept the last unit's mark")
            -- the answer changes: the event asks, a pass draws
            answer = true
            fire("QUEST_LOG_UPDATE")
            assert(not p.quest.__shown, "the event alone must not draw")
            fire("PLAYER_TARGET_CHANGED")
            assert(p.quest.__shown, "the mark follows a changed answer")
            answer = false
            fire("UNIT_QUEST_LOG_CHANGED", "player")
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "the mark stayed after the quest was gone")
            local n = calls
            fire("PLAYER_TARGET_CHANGED")
            assert(calls == n, "a pass must not ask the game")
            answer = 1
            fire("QUEST_LOG_UPDATE")
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "only a true answer counts")
            answer = SECRET
            fire("QUEST_LOG_UPDATE")
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "a secret answer shows no mark")
            answer = "error"
            fire("QUEST_LOG_UPDATE")
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "an erroring answer shows no mark")
            answer = true
            fire("QUEST_LOG_UPDATE")
            settings.nameplateQuestMark = false
            fire("QUEST_LOG_UPDATE")
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "the setting off hides the mark")
            settings.nameplateQuestMark = true
            fire("QUEST_LOG_UPDATE")
            fire("PLAYER_TARGET_CHANGED")
            assert(p.quest.__shown, "the setting on shows it again")
            -- a secret name width hides the mark for the pass and breaks nothing
            p.name.GetStringWidth = function() return SECRET end
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.quest.__shown, "a secret name width hides the mark")
            -- (the same with a raid marker on the plate)
            _G.GetRaidTargetIndex = function() return 1 end
            _G.SetRaidTargetIconTexture = function() end
            p.name.GetStringWidth = nil
            fire("PLAYER_TARGET_CHANGED")
            assert(p.mark.__shown, "a raid marker with a plain name width shows")
            p.name.GetStringWidth = function() return SECRET end
            fire("PLAYER_TARGET_CHANGED")
            assert(not p.mark.__shown, "a secret name width hides the raid marker")
            p.name.GetStringWidth = nil
            fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
            assert(active.nameplate2 and active.nameplate2.ours, "the nameplates stopped after a secret width")
        end)
        fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
        settings.nameplateQuestMark, _G.issecretvalue, _G.C_NamePlate, C_QuestLog.UnitIsRelatedToActiveQuest = unpack(saved, 1, 4)
        _G.GetRaidTargetIndex, _G.SetRaidTargetIconTexture = raidIndex, raidSet
        if not ok then error(e, 0) end
    end },
    -- (other players' names hidden: not the group's, not those who can attack you, not an NPC's)
    { name = "nameplate other players' names", fn = function()
        local IN = rawget(_G, "ImprovedForever") and ImprovedForever.Interface
        if not (IN and IN.Nameplates and IN.Settings) then return end
        local events
        for _, f in ipairs(frames) do
            if f.__events.NAME_PLATE_UNIT_ADDED then events = f end
        end
        local active = events and Up(events.__scripts.OnEvent, "active", 3)
        if not active then return end
        local settings = IN.Settings()
        local keys = { "UnitIsPlayer", "UnitInParty", "UnitInRaid", "UnitCanAttack", "C_NamePlate", "UnitAffectingCombat" }
        local combatOnly, fighting = settings.nameplateBarCombatOnly, false
        local saved, names, bars = {}, settings.nameplateHidePlayerNames, settings.nameplateHideBarPlayers
        for _, k in ipairs(keys) do saved[k] = rawget(_G, k) end
        local player, party, hostile
        local function look(isPlayer, inParty, canAttack)
            player, party, hostile = isPlayer, inParty, canAttack
            fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
            fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
            local p = active.nameplate1 and active.nameplate1.ours
            assert(p, "no plate of ours")
            return p, p.name.__shown and true or false, p.bar.__shown and true or false
        end
        local ok, e = pcall(function()
            _G.UnitIsPlayer = function() return player end
            _G.UnitInParty = function() return party end
            _G.UnitInRaid = function() return nil end
            _G.UnitCanAttack = function(a) return a ~= "player" and hostile end
            _G.C_NamePlate = { GetNamePlateForUnit = function() return Frame() end }
            settings.nameplateHidePlayerNames, settings.nameplateHideBarPlayers = true, false
            local p, name, bar = look(true, false, false)
            assert(not name and bar and not p.badge.__shown and p.height == 2, "a stranger: a thin line alone")
            settings.nameplateHideBarPlayers = true
            p, name, bar = look(true, false, false)
            assert(not name and not bar and p.bare, "a stranger with the line off: nothing")
            p, name, bar = look(true, true, false)
            assert(name and bar and p.height > 2 and not p.bare, "the group keeps name and line")
            p, name, bar = look(true, false, true)
            assert(name and bar, "a player who can attack you keeps name and line")
            p, name = look(false, false, false)
            assert(name, "an NPC keeps its name")
            -- (joining the group: the next pass brings both back on the same plate)
            look(true, false, false)
            party = true
            fire("PLAYER_TARGET_CHANGED")
            p = active.nameplate1.ours
            assert(p.name.__shown and p.bar.__shown and not p.bare, "a stranger who joins gets name and line")
            settings.nameplateHidePlayerNames = false
            p, name, bar = look(true, false, false)
            assert(name and not bar, "the setting off: the name alone, as the line's setting says")
            -- (the health line only in combat: a mob's alone)
            settings.nameplateHideBarPlayers, settings.nameplateBarCombatOnly = false, true
            _G.UnitAffectingCombat = function() return fighting end
            _G.UnitCanAttack = function() return hostile end
            _, name, bar = look(false, false, true)
            assert(name and not bar, "a calm mob: no line")
            fighting = true
            _, name, bar = look(false, false, true)
            assert(name and bar, "a fighting mob: its line")
            fighting = false
            _, name, bar = look(true, false, false)
            assert(name and bar, "a calm player keeps the line")
        end)
        fire("NAME_PLATE_UNIT_REMOVED", "nameplate1")
        settings.nameplateHidePlayerNames, settings.nameplateHideBarPlayers = names, bars
        settings.nameplateBarCombatOnly = combatOnly
        for _, k in ipairs(keys) do _G[k] = saved[k] end
        if not ok then error(e, 0) end
    end },
    -- (spell text events come in bursts at login: the presses are built again once)
    { name = "actions: spell text events gathered into one rebuild", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.Override and IF.Override.Apply and IF.Override.ApplyKeys and IF.db) then return end
        local apply, keys, after = IF.Override.Apply, IF.Override.ApplyKeys, C_Timer.After
        local applied, keyed, rings, timers = 0, 0, 0, {}
        local ringApply = IF.ApplyRingBindings
        IF.Override.Apply = function() applied = applied + 1 end
        IF.Override.ApplyKeys = function() keyed = keyed + 1 end
        IF.ApplyRingBindings = function() rings = rings + 1 end
        C_Timer.After = function(_, fn) timers[#timers + 1] = fn end
        local ok, e = pcall(function()
            for _ = 1, 10 do fire("SPELL_TEXT_UPDATE") end
            assert(#timers == 1 and applied == 0, "ten text events must wait for one timer: " .. #timers)
            timers[1]()
            assert(applied == 1 and keyed == 1, "the gathered events must rebuild once: " .. applied .. "/" .. keyed)
            assert(rings == 1, "the R3 combinations must be built again once: " .. rings)
            fire("SPELL_TEXT_UPDATE")
            assert(#timers == 2, "a later burst must be gathered again")
            -- (without the Wheel module the rebuild still runs)
            IF.ApplyRingBindings = nil
            timers[2]()
            assert(applied == 2, "the rebuild must run without the Wheel module")
        end)
        IF.Override.Apply, IF.Override.ApplyKeys, C_Timer.After = apply, keys, after
        IF.ApplyRingBindings = ringApply
        if not ok then error(e, 0) end
    end },
    -- (a crossbar slot holds a pinned rank as the plain spell: binding it again moves it off its old press, "Highest" stays)
    { name = "bind editor: a pinned rank moves off a crossbar press", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local P, B = IF and IF.Binds and IF.Binds.Editor, IF and IF.Binds
        local AC, N, O, menu = IF and IF.Actions, IF and IF.Native, IF and IF.Override, IF and IF.Menu
        if not (P and B and AC and AC.PinnedRank and N and O and menu and B.ActionDef) then return end
        local pinned = AC.PinnedRank(1)
        local e = { name = "Heal", action = pinned }
        local crossbar = { XBAR1 = true, XBAR2 = true }
        local held = {}
        local saved = { N.SlotOf, N.Get, N.Set, N.Clear, O.Get, O.Set, B.All, B.Conflicts, B.Take, IF.InCombat,
            menu.Toast, menu.Render, P.picker }
        local toast, book
        local ok, err = pcall(function()
            N.SlotOf = function(spec) return crossbar[spec] and 1 or nil end
            N.Get = function(spec) return held[spec] end
            N.Set = function(spec, action) held[spec] = (action:gsub(":rank$", "")) return true end
            N.Clear = function(spec) held[spec] = nil end
            O.Get = function(spec) return held[spec] end
            O.Set = function(spec, action) held[spec] = action end
            B.All = function()
                local list = {}
                for _, spec in ipairs({ "XBAR1", "XBAR2", "PAD3", "PAD4" }) do list[#list + 1] = B.ActionDef(spec) end
                return list
            end
            B.Conflicts = function() return {} end
            B.Take = function() return {} end
            IF.InCombat = function() return false end
            menu.Toast = function(text) toast = text end
            menu.Render = function() end
            P.picker = { LoadList = function() end }
            P:BindAction(e, "XBAR1")
            assert(held.XBAR1 == "spell:1", "the slot holds the plain spell: " .. tostring(held.XBAR1))
            P:BindAction(e, "XBAR1")
            assert(toast:find("already"), "the same press again must say it is there already: " .. tostring(toast))
            P:BindAction(e, "XBAR2")
            assert(held.XBAR1 == nil and held.XBAR2 == "spell:1", "the old crossbar press wasn't cleared")
            assert(toast:find("was"), "the toast has no old press: " .. tostring(toast))
            held.PAD3 = "spell:1"
            P:BindAction(e, "PAD4")
            assert(held.PAD3 == "spell:1", "Highest on an override press must stay")
            assert(held.XBAR2 == nil and held.PAD4 == pinned, "the pinned rank didn't move to the override press")
            -- (S-191: the pinned top rank cannot be told from Highest on a crossbar slot: that press stays)
            book = IF.GetSpellbookSpells
            local top = 1
            IF.GetSpellbookSpells = function() return { { spellID = top, ranks = { { id = 1 }, { id = 2 } } } } end
            held = { XBAR1 = "spell:1" }
            P:BindAction(e, "PAD4")
            assert(held.XBAR1 == "spell:1" and held.PAD4 == pinned, "Highest on the bar was cleared by the top rank elsewhere")
            top = 2
            held = { XBAR1 = "spell:1" }
            P:BindAction(e, "PAD4")
            assert(held.XBAR1 == nil and held.PAD4 == pinned, "a pinned lower rank must move off the crossbar press")
        end)
        if book then IF.GetSpellbookSpells = book end
        N.SlotOf, N.Get, N.Set, N.Clear, O.Get, O.Set, B.All, B.Conflicts, B.Take, IF.InCombat,
            menu.Toast, menu.Render, P.picker = unpack(saved, 1, 13)
        if not ok then error(err, 0) end
    end },
    -- (the camera a removed module saved is put back at login, once)
    { name = "login: saved camp camera restored", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        if not (IF and IF.charDB) then return end
        local c = C_CVar
        local saved = { c.SetCVar, c.SetTempCVar, c.RemoveTempCVar, c.GetCVarBool, IF.charDB.campCamSaved }
        local set, temp = {}, {}
        local ok, e = pcall(function()
            c.SetCVar = function(name, v) set[name] = v end
            c.SetTempCVar = function(name, v) temp[name] = v end
            c.RemoveTempCVar = function(name) temp[name] = "removed" end
            c.GetCVarBool = function() return true end
            IF.charDB.campCamSaved = { zoom = 5, centered = "1", cvars = { test_cameraOverShoulder = "0.5", cameraZoomSpeed = 20 } }
            fire("PLAYER_LOGIN")
            assert(set.test_cameraOverShoulder == "0.5" and set.cameraZoomSpeed == "20", "the saved cvars weren't set back")
            assert(temp.CameraKeepCharacterCentered == "1", "the centered temp cvar wasn't set back")
            assert(IF.charDB.campCamSaved == nil, "the save wasn't forgotten")
            set = {}
            fire("PLAYER_LOGIN")
            assert(next(set) == nil, "a second login set cvars again")
            IF.charDB.campCamSaved = { cvars = {}, centered = "0" }
            c.GetCVarBool = function() return false end
            fire("PLAYER_LOGIN")
            assert(temp.CameraKeepCharacterCentered == "removed", "the temp cvar wasn't removed without a pad")
        end)
        c.SetCVar, c.SetTempCVar, c.RemoveTempCVar, c.GetCVarBool, IF.charDB.campCamSaved = unpack(saved, 1, 5)
        if not ok then error(e, 0) end
    end },
    -- (S-196: the quest cards' sort, from the player's saved setting, the watch list only read)
    { name = "quest cards: sort", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN = IF and IF.Interface
        if not (IN and IN.QuestSort and IN.QuestSettings and IF.charDB and IF.InterfaceEditor) then return end
        local ticker
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            if fn and Up(fn, "Quests", 3) then ticker = f end
        end
        assert(ticker, "no quest cards ticker")
        local tick = ticker.__scripts.OnUpdate
        local Quests, pad = Up(tick, "Quests", 3), Up(tick, "pad", 3)
        local names = { "GetNumQuestWatches", "GetQuestIDForQuestWatchIndex", "GetLogIndexForQuestID", "GetInfo",
            "GetNumQuestLogEntries", "IsComplete", "ReadyForTurnIn", "GetRequiredMoney", "GetDistanceSqToQuest",
            "GetTitleForQuestID", "AddQuestWatch", "RemoveQuestWatch", "GetQuestObjectives" }
        local savedQL, savedG = {}, { GetNumQuestLeaderBoards = rawget(_G, "GetNumQuestLeaderBoards"),
            GetRealZoneText = rawget(_G, "GetRealZoneText"), GetTime = GetTime, GetMoney = rawget(_G, "GetMoney"),
            C_SuperTrack = rawget(_G, "C_SuperTrack") }
        for _, n in ipairs(names) do savedQL[n] = C_QuestLog[n] end
        local savedDB, savedSort, savedPad = IF.charDB.questTracker, IN.QuestSort.Sort, IF.Input.Pad
        local savedHeld, toast, dim = pad.on, IF.Menu.Toast, IF.Focus.DimNative
        IF.Menu.Toast, IF.Focus.DimNative = function() end, function() end
        -- the watch order 5 1 4 2 3, the log under three zone headers
        local log = {
            { isHeader = true, title = "Westfall" }, { questID = 1, title = "Delta", level = 12 },
            { questID = 4, title = "bravo", level = 8 },
            { isHeader = true, title = "Elwynn" }, { questID = 2, title = "alpha", level = 10 },
            { questID = 5, title = "Echo", level = 10 },
            { isHeader = true, title = "Duskwood" }, { questID = 3, title = "Charlie", level = 12 },
        }
        local watch = { 5, 1, 4, 2, 3 }
        local by = {}
        for i, e in ipairs(log) do if e.questID then e.index = i by[e.questID] = e end end
        local distance = { [1] = { 400, true }, [2] = { 900, true }, [4] = { 100, true }, [5] = { 1, false } }
        local done, boards, need, money, focus, writes, now = { [4] = true }, {}, 0, 0, nil, 0, 1000
        local ok, e = pcall(function()
            C_QuestLog.GetNumQuestWatches = function() return #watch end
            C_QuestLog.GetQuestIDForQuestWatchIndex = function(i) return watch[i] end
            C_QuestLog.GetLogIndexForQuestID = function(id) return by[id] and by[id].index end
            C_QuestLog.GetNumQuestLogEntries = function() return #log end
            C_QuestLog.GetInfo = function(i) return log[i] end
            C_QuestLog.IsComplete = function(id) return done[id] or false end
            C_QuestLog.ReadyForTurnIn = function() return false end
            C_QuestLog.GetRequiredMoney = function() return need end
            C_QuestLog.GetDistanceSqToQuest = function(id) if distance[id] then return unpack(distance[id]) end end
            C_QuestLog.GetTitleForQuestID = function(id) return by[id] and by[id].title end
            C_QuestLog.GetQuestObjectives = function() return {} end
            C_QuestLog.AddQuestWatch = function() writes = writes + 1 end
            C_QuestLog.RemoveQuestWatch = function() writes = writes + 1 end
            _G.GetNumQuestLeaderBoards = function(index) return boards[index] or 1 end
            _G.GetRealZoneText = function() return "Westfall" end
            _G.GetMoney = function() return money end
            _G.GetTime = function() return now end
            _G.C_SuperTrack = { GetSuperTrackedQuestID = function() return focus or 0 end }
            pad.on = false
            local function order(hold)
                return table.concat(Quests(focus, hold), " ")
            end
            local function setup(sort, completed, zoneFirst)
                IF.charDB.questTracker = { sort = sort, sortCompleted = completed, currentZoneFirst = zoneFirst }
                IN.QuestSort.Changed()
            end
            local function expect(want, sort, completed, zoneFirst, label)
                setup(sort, completed, zoneFirst ~= false)
                local got = order()
                assert(got == want, (label or sort .. "/" .. completed) .. ": want " .. want .. ", got " .. got)
            end
            expect("5 1 4 2 3", "none", "none")
            expect("4 2 5 3 1", "level", "none")
            expect("3 1 2 5 4", "levelReversed", "none")
            expect("2 4 3 1 5", "title", "none")
            expect("4 1 2 3 5", "distance", "none")
            expect("4 1 3 2 5", "zone", "none", true, "zone, current zone first")
            by[3].isOnMap = true
            expect("3 4 1 2 5", "zone", "none", true, "zone, quest 3 on the map")
            by[3].isOnMap = nil
            expect("3 2 5 4 1", "zone", "none", false, "zone, current zone first off")
            expect("4 5 1 2 3", "none", "top")
            expect("5 1 2 3 4", "none", "bottom")
            expect("2 5 3 1 4", "level", "bottom")
            expect("4 3 1 2 5", "levelReversed", "top")
            -- the current zone only counts with the sort by zone
            expect("4 2 5 3 1", "level", "none", true, "level, current zone first on")
            focus = 3
            expect("3 4 2 5 1", "level", "none", true, "level, quest 3 focused")
            focus = nil
            assert(writes == 0, "the watch list was written")
            -- no objectives count as completed, unless the money is missing
            boards[by[2].index] = 0
            done = {}
            expect("2 5 1 4 3", "none", "top", true, "no objectives")
            need = 10
            expect("5 1 4 2 3", "none", "top", true, "required money missing")
            need = 0
            boards = {}
            done = { [4] = true }
            -- a saved table is used as it is
            IF.charDB.questTracker = { sort = "level", sortCompleted = "bottom", currentZoneFirst = true,
                focusFirst = true, objectiveSound = true }
            IN.QuestSort.Changed()
            assert(order() == "2 5 3 1 4", "the saved table was not used")
            local saved = IN.QuestSettings()
            assert(saved.sort == "level" and saved.sortCompleted == "bottom" and saved.currentZoneFirst == true
                and saved.focusFirst == true and saved.objectiveSound == true, "a saved value was changed")
            IF.charDB.questTracker = nil
            local fresh = IN.QuestSettings()
            assert(fresh.sort == "none" and fresh.sortCompleted == "none" and fresh.currentZoneFirst == true,
                "the defaults")
            -- a change shows after an event (a level), after 2 s (a distance), after a row's choice
            setup("level", "none", true)
            assert(order() == "4 2 5 3 1")
            by[4].level = 20
            assert(order() == "4 2 5 3 1", "a level changed before any event")
            fire("QUEST_LOG_UPDATE")
            assert(order() == "2 5 3 1 4", "a level changed, after QUEST_LOG_UPDATE: " .. order())
            for _, event in ipairs({ "QUEST_WATCH_LIST_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY" }) do
                by[4].level = 8
                fire("QUEST_LOG_UPDATE")
                assert(order() == "4 2 5 3 1")
                by[4].level = 20
                assert(order() == "4 2 5 3 1", "a level changed before " .. event)
                fire(event)
                assert(order() == "2 5 3 1 4", "the order not worked out again after " .. event)
            end
            by[4].level = 8
            fire("QUEST_LOG_UPDATE")
            setup("distance", "none", true)
            assert(order() == "4 1 2 3 5")
            distance[2] = { 50, true }
            now = now + 1
            assert(order() == "4 1 2 3 5", "a distance changed before 2 s")
            now = now + 1
            assert(order() == "2 4 1 3 5", "a distance changed, after 2 s: " .. order())
            distance[2] = { 900, true }
            local rows = {}
            IF.InterfaceEditor.group, IF.InterfaceEditor.section = 2, "Sidebar/Quests"
            for _, item in ipairs(IF.InterfaceEditor:Fields()) do rows[item.key] = item end
            assert(rows.questSort and rows.questSortCompleted and rows.questZoneFirst, "the settings rows")
            rows.questSort.choose("title")
            assert(order() == "2 4 3 1 5", "the sort row did not change the order: " .. order())
            rows.questSortCompleted.choose("bottom")
            assert(order() == "2 3 1 5 4", "the completed row did not change the order: " .. order())
            rows.questSortCompleted.choose("none")
            rows.questSort.choose("zone")
            assert(order() == "4 1 3 2 5")
            rows.questZoneFirst.choose("off")
            assert(order() == "3 2 5 4 1", "the zone row did not change the order: " .. order())
            assert(IF.charDB.questTracker.currentZoneFirst == false, "the zone row did not write the setting")
            -- hold: the order stays, a new quest goes last; then the new order shows
            setup("level", "none", true)
            assert(order() == "4 2 5 3 1")
            by[4].level = 20
            fire("QUEST_LOG_UPDATE")
            assert(order(true) == "4 2 5 3 1", "hold: the order moved")
            log[#log + 1] = { questID = 6, title = "Zulu", level = 1, index = #log + 1 }
            by[6] = log[#log]
            table.insert(watch, 1, 6)
            assert(order(true) == "4 2 5 3 1 6", "hold: a new quest goes last: " .. order(true))
            assert(order() == "6 2 5 3 1 4", "after hold the new order shows: " .. order())
            table.remove(watch, 1)
            log[#log], by[6] = nil, nil
            by[4].level = 8
            -- the cards' ticker holds the order while the pad is on them
            setup("level", "none", true)
            IF.Input.Pad = function() return true end
            local holds = {}
            IN.QuestSort.Sort = function(ids, hold)
                holds[#holds + 1] = hold and true or false
                return savedSort(ids, hold)
            end
            tick(ticker, 1)
            pad.on = true
            tick(ticker, 1)
            pad.on = false
            assert(holds[1] == false and holds[2] == true,
                "the ticker did not pass the pad's state: " .. tostring(holds[1]) .. " " .. tostring(holds[2]))
            assert(writes == 0, "the watch list was written")
        end)
        pad.on, IF.Menu.Toast, IF.Focus.DimNative = savedHeld, toast, dim
        IN.QuestSort.Sort, IF.Input.Pad = savedSort, savedPad
        IF.charDB.questTracker = savedDB
        for _, n in ipairs(names) do C_QuestLog[n] = savedQL[n] end
        for k, v in pairs(savedG) do rawset(_G, k, v) end
        IN.QuestSort.Changed()
        if not ok then error(e, 0) end
    end },
    -- (S-197: the objective sound, now Immersion's, follows the watched quests)
    { name = "objective sound", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN = IF and IF.Interface
        if not (IN and IN.QuestSettings and IF.charDB) then return end
        local scan
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnEvent
            if fn and f.__events.QUEST_LOG_UPDATE and Up(fn, "objectives", 0) then scan = f end
        end
        assert(scan, "no objective sound frame")
        local names = { "GetNumQuestWatches", "GetQuestIDForQuestWatchIndex", "GetLogIndexForQuestID" }
        local savedQL, savedG = {}, { GetNumQuestLeaderBoards = rawget(_G, "GetNumQuestLeaderBoards"),
            GetQuestLogLeaderBoard = rawget(_G, "GetQuestLogLeaderBoard"), PlaySound = rawget(_G, "PlaySound") }
        for _, n in ipairs(names) do savedQL[n] = C_QuestLog[n] end
        local savedDB = IF.charDB.questTracker
        local watched, boards, finished, plays = 7, 2, { false, false }, 0
        local ok, e = pcall(function()
            C_QuestLog.GetNumQuestWatches = function() return 1 end
            C_QuestLog.GetQuestIDForQuestWatchIndex = function() return watched end
            C_QuestLog.GetLogIndexForQuestID = function() return 3 end
            _G.GetNumQuestLeaderBoards = function() return boards end
            _G.GetQuestLogLeaderBoard = function(i) return "", "", finished[i] end
            _G.PlaySound = function() plays = plays + 1 end
            IF.charDB.questTracker = nil
            local function update(want, why)
                fire("QUEST_LOG_UPDATE")
                assert(plays == want, why .. ": " .. plays .. " sounds, want " .. want)
            end
            -- first seen finished: silent
            finished = { true, true }
            update(0, "first seen finished")
            update(0, "finished stays finished")
            -- unfinished, then finished: once; the same event again: silent
            watched, finished = 8, { false, false }
            update(0, "first seen unfinished")
            finished = { true, false }
            update(1, "an objective finished")
            update(1, "the same event again")
            -- a switch off: silent
            IF.charDB.questTracker = { objectiveSound = false }
            finished = { true, true }
            update(1, "sound off")
            -- an objective that is new, and finished at once, is no completion
            IF.charDB.questTracker = nil
            watched, boards, finished = 9, 1, { false }
            update(1, "one objective")
            boards, finished = 2, { false, true }
            update(1, "a new objective, finished at once")
            assert(IN.QuestSettings().objectiveSound == true, "the sound is on by default")
        end)
        IF.charDB.questTracker = savedDB
        for _, n in ipairs(names) do C_QuestLog[n] = savedQL[n] end
        for k, v in pairs(savedG) do rawset(_G, k, v) end
        fire("QUEST_LOG_UPDATE")
        if not ok then error(e, 0) end
    end },
    -- (S-197: the game's own tracker is faded while the quest cards show, never by its alpha)
    { name = "quest cards: the game's tracker", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IN = IF and IF.Interface
        if not (IN and IN.QuestPeek and IF.db and IF.Focus) then return end
        local ticker
        for _, f in ipairs(frames) do
            local fn = f.__scripts.OnUpdate
            if fn and Up(fn, "HideGameTracker", 3) then ticker = f end
        end
        assert(ticker, "no quest cards ticker")
        local tick = ticker.__scripts.OnUpdate
        local header, nine, module = Frame(), Frame(), Frame()
        local native = Frame()
        native.Header, native.NineSlice, native.modules = header, nine, { module }
        local state = {}
        local saved = { IF.Focus.Fade, rawget(_G, "ObjectiveTrackerFrame"), rawget(_G, "EditModeManagerFrame"),
            IN.Settings().questPeek }
        local edit = false
        local ok, e = pcall(function()
            IF.Focus.Fade = function(region, on) state[region] = on end
            rawset(_G, "ObjectiveTrackerFrame", native)
            rawset(_G, "EditModeManagerFrame", { IsEditModeActive = function() return edit end })
            local function all(want, why)
                for name, part in pairs({ header = header, nine = nine, module = module }) do
                    assert(state[part] == want, why .. ": " .. name .. " is " .. tostring(state[part]))
                end
            end
            IN.Settings().questPeek = true
            tick(ticker, 1)
            all(true, "cards on")
            IN.Settings().questPeek = false
            tick(ticker, 1)
            all(false, "cards off")
            IN.Settings().questPeek = true
            tick(ticker, 1)
            all(true, "cards on again")
            edit = true
            tick(ticker, 1)
            all(false, "Edit Mode")
            edit = false
            tick(ticker, 1)
            all(true, "Edit Mode left")
        end)
        IN.Settings().questPeek = false
        pcall(tick, ticker, 1)
        IF.Focus.Fade, IN.Settings().questPeek = saved[1], saved[4]
        rawset(_G, "ObjectiveTrackerFrame", saved[2])
        rawset(_G, "EditModeManagerFrame", saved[3])
        if not ok then error(e, 0) end
    end },
    -- (S-193: a bag frame whose EnumerateValidItems gives nothing is walked by the bag arrows, junk coins and the loot light)
    { name = "bag buttons: a frame giving nothing", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local UP, J = IF and IF.Upgrades, IF and IF.Junk
        local arrows = UP and UP.Refresh and Up(UP.Refresh, "UpdateArrows", 0)
        local coins = J and J.RefreshBags and Up(J.RefreshBags, "UpdateCoins", 0)
        assert(IF and IF.BagButtons, "IF.BagButtons is missing")
        local frame = Frame()
        frame:Show()
        frame.EnumerateValidItems = function() end
        for _ in IF.BagButtons(frame) do error("a frame giving nothing gave a button") end
        local button = Frame()
        button.GetBagID, button.GetID = function() return 2 end, function() return 3 end
        local saved, getLink = rawget(_G, "ContainerFrameCombinedBags"), C_Container.GetContainerItemLink
        local ok, e = pcall(function()
            C_Container.GetContainerItemLink = function() end
            if arrows then arrows(frame) end
            if coins then coins(frame) end
            frame.EnumerateValidItems = function()
                return function(_, last) if not last then return 1, button end end
            end
            if arrows then arrows(frame) end
            if coins then coins(frame) end
        end)
        _G.ContainerFrameCombinedBags, C_Container.GetContainerItemLink = saved, getLink
        if not ok then error(e, 0) end
    end },
    -- (S-193: "Keep for quests to come": on keeps an item for a quest not taken yet, off judges it as any, its note stays)
    { name = "item verdict: a quest still to come", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IV, GD = IF and IF.ItemValue, IF and IF.GameData
        if not (IV and IV.Judge and IV.Settings and GD) then return end
        local starts, open, inLog = nil, true, false
        local saved = { GD.ItemQuests, GD.QuestOpen, GD.SoldByVendor, C_Container.GetContainerItemInfo,
            C_Item.GetItemInfo, C_QuestLog.GetLogIndexForQuestID, GameTooltip.GetOwner, GameTooltip.AddLine,
            IV.Settings().keepFutureQuests }
        local lines = {}
        local ok, e = pcall(function()
            GD.ItemQuests = function() return starts, { 77 } end
            GD.QuestOpen = function() return open end
            GD.SoldByVendor = function() return false end
            C_Container.GetContainerItemInfo = function()
                return { itemID = 5, stackCount = 1, isBound = false, quality = 1, hyperlink = "|Hitem:5|h[Fang]|h" }
            end
            C_Item.GetItemInfo = function() return "Fang", "|Hitem:5|h[Fang]|h", 1, 1, 1, nil, nil, nil, "", nil, 100, 0, 0, 0 end
            C_QuestLog.GetLogIndexForQuestID = function() return inLog and 1 or nil end
            local owner = { GetBagID = function() return 0 end, GetID = function() return 1 end }
            GameTooltip.GetOwner = function() return owner end
            GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
            local function judge()
                IV.Changed()
                return IV.Judge(0, 1)
            end
            local function tip()
                lines = {}
                for _, fn in ipairs(tooltipPostCalls) do pcall(fn, GameTooltip, { id = 5 }) end
                return lines[#lines]
            end
            IV.Settings().keepFutureQuests = true
            local on = judge()
            assert(on and on.verdict == "keep" and on.tag == "Quest", "switch on: a quest to come keeps the item ")
            -- (the tooltip is Junk's: only with that module loaded)
            local junk = IF.Junk ~= nil
            assert(on.quest and (not junk or tip() == on.quest), "switch on: the tooltip names the quest")
            IV.Settings().keepFutureQuests = false
            local off = judge()
            assert(off.verdict ~= "keep" and off.tag ~= "Quest", "switch off: the item is judged as any")
            assert(off.why:sub(-#off.quest - 1) == off.quest .. ")", "switch off: the reason ends with the quest")
            assert(off.quest == on.quest and (not junk or tip() == off.quest),
                "switch off: the tooltip still names the quest")
            inLog = true
            assert(judge().verdict == "keep", "switch off: a quest in the log still keeps the item")
            inLog, starts = false, 77
            assert(judge().verdict == "keep", "switch off: an item that starts a quest is still kept")
        end)
        GD.ItemQuests, GD.QuestOpen, GD.SoldByVendor, C_Container.GetContainerItemInfo = unpack(saved, 1, 4)
        C_Item.GetItemInfo, C_QuestLog.GetLogIndexForQuestID = saved[5], saved[6]
        GameTooltip.GetOwner, GameTooltip.AddLine, IV.Settings().keepFutureQuests = saved[7], saved[8], saved[9]
        IV.Changed()
        if not ok then error(e, 0) end
    end },
    -- (S-281: an upgrade for another character is kept and names him; a bag slot shows his initial in a dot, never with the junk coin)
    { name = "item verdict: for a twink", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local IV, GD, UP = IF and IF.ItemValue, IF and IF.GameData, IF and IF.Upgrades
        if not (IV and IV.Judge and IV.Settings and GD and UP and UP.AltUpgrade) then return end
        local bound, itemID = false, 11
        -- id and link of each item: name, link, quality, item level, min level, -, -, -, equip slot, -, price, class, subclass, bind type
        local function gear(id, subclass, int, weaponLoc)
            return { id = id, subclass = subclass, int = int, loc = weaponLoc, link = "|Hitem:" .. id .. "|h[Item" .. id .. "]|h" }
        end
        -- (21: a one-hand sword, 22: a polearm)
        local items = { gear(11, 1, 20), gear(12, 4, 20), gear(98, 1, 5), gear(97, 1, 10), gear(99, 1, 100),
            gear(21, 7, 20, "INVTYPE_WEAPON"), gear(22, 6, 20, "INVTYPE_2HWEAPON"),
            gear(29, 7, 20, "INVTYPE_WEAPONOFFHAND") }
        local byKey = {}
        for _, it in ipairs(items) do byKey[it.id], byKey[it.link] = it, it end
        local saved = { GD.ItemQuests, GD.QuestOpen, GD.SoldByVendor, GD.Recipes, C_Container.GetContainerItemInfo,
            C_Item.GetItemInfo, C_Item.GetItemStats, rawget(_G, "GetInventoryItemLink"), IF.db.charSkills,
            IV.Settings().alts }
        local savedSkills, savedInstant = GD.PlayerSkills, C_Item.GetItemInfoInstant
        local ok, e = pcall(function()
            GD.ItemQuests = function() return nil, {} end
            GD.QuestOpen = function() return true end
            GD.SoldByVendor = function() return false end
            GD.Recipes = function() return { teaches = { [13] = 500 }, uses = { [15] = { 500 } }, rows = { [500] = { "Tailoring" } } } end
            GD.PlayerSkills = function() return {} end
            C_Item.GetItemInfo = function(x)
                local it = byKey[x]
                if it then
                    return "Item" .. it.id, it.link, 2, 20, 10, nil, nil, nil, it.loc or "INVTYPE_CHEST", nil, 100,
                        it.loc and Enum.ItemClass.Weapon or Enum.ItemClass.Armor, it.subclass, 2
                elseif x == 13 then
                    return "Pattern", "|Hitem:13|h[Pattern]|h", 1, 1, 1, nil, nil, nil, "", nil, 100, 9, 0, 2
                elseif x == 23 then
                    return "Satchel", "|Hitem:23|h[Satchel]|h", 1, 1, 1, nil, nil, nil, "", nil, 100, 1, 0, 0
                elseif x == 14 then
                    return "Fang", "|Hitem:14|h[Fang]|h", 0, 1, 1, nil, nil, nil, "", nil, 10, 15, 0, 0
                elseif x == 15 then
                    return "Silk", "|Hitem:15|h[Silk]|h", 1, 1, 1, nil, nil, nil, "", nil, 10, 7, 5, 0
                end
            end
            C_Item.GetItemStats = function(link)
                local it = byKey[link]
                return it and { ITEM_MOD_INTELLECT_SHORT = it.int, ITEM_MOD_STRENGTH_SHORT = it.int } or {}
            end
            -- (the player wears a better chest than any: never an upgrade for him)
            GetInventoryItemLink = function(_, slot) return (slot == 5 or slot == 16 or slot == 17) and byKey[99].link or nil end
            C_Container.GetContainerItemInfo = function(_, slot)
                local id = slot == 2 and 14 or itemID
                return { itemID = id, stackCount = 1, isBound = bound, quality = id == 14 and 0 or 2,
                    hyperlink = (byKey[id] or { link = "|Hitem:" .. id .. "|h[X]|h" }).link }
            end
            IV.Settings().alts = true
            local function twink(name, class, worn)
                return { realm = "Realm", faction = "Alliance", name = name, class = class, level = 20,
                    worn = worn, skills = { Tailoring = 100 }, seen = time() }
            end
            local function set(...)
                IF.db.charSkills = {}
                for _, t in ipairs({ ... }) do IF.db.charSkills["Realm-" .. t.name] = t end
                UP.Refresh()
                IV.Changed()
            end
            local function judge(id, isBound)
                itemID, bound = id, isBound or false
                IV.Changed()
                UP.Refresh()
                return IV.Judge(0, 1)
            end
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }))
            local up = judge(11)
            assert(up and up.verdict == "keep" and up.tag == "Upgrade", "an upgrade for a twink is kept: " .. tostring(up and up.verdict .. up.tag))
            assert(up.why:find("Aria", 1, true), "the reason names the twink: " .. up.why)
            assert(up.alt == "Aria" and up.altClass == "MAGE", "the entry says whom for")
            assert(judge(11, true).alt == nil, "a soulbound item is not kept for a twink")
            assert(judge(12).alt == nil, "plate is no upgrade for a mage")
            set(twink("Wulf", "WARRIOR", {}))
            assert(judge(11).alt == nil, "cloth is no upgrade for a warrior (his own class's armor type)")
            -- (but it is when he wears cloth in that slot: the type worn there counts)
            C_Item.GetItemInfoInstant = function(x)
                local it = byKey[x]
                if it then return it.id, nil, nil, "INVTYPE_CHEST", nil, Enum.ItemClass.Armor, it.subclass end
                return savedInstant(x)
            end
            set(twink("Wulf", "WARRIOR", { [5] = byKey[98].link }))
            local worn = judge(11)
            C_Item.GetItemInfoInstant = savedInstant
            assert(worn.alt == "Wulf", "cloth over the cloth a warrior wears is an upgrade for him")
            -- (a reagent of your own professions comes before a twink's upgrade)
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }))
            local recipes = GD.Recipes
            GD.Recipes = function() local r = recipes(); r.uses[11] = { 500 }; return r end
            GD.PlayerSkills = function() return { Tailoring = true } end
            local own = judge(11)
            GD.Recipes, GD.PlayerSkills = recipes, function() return {} end
            assert(own.tag == "Reagent" and own.why:find("Used by your", 1, true), "your own reagent before a twink's upgrade: " .. own.why)
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }))
            IV.Settings().alts = false
            assert(judge(11).alt == nil, "the switch off: not kept for a twink")
            IV.Settings().alts = true
            -- (best of several)
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }), twink("Bora", "MAGE", { [5] = byKey[97].link }))
            assert(judge(11).alt == "Aria", "the larger gain wins")
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }), twink("Bora", "MAGE", {}))
            assert(judge(11).alt == "Bora", "an empty slot beats any gain")
            -- a recipe of a twink's profession (S-112)
            set(twink("Aria", "MAGE", {}))
            local recipe = judge(13)
            assert(recipe.verdict == "keep" and recipe.alt == "Aria" and recipe.altClass == "MAGE", "a recipe names the twink and class")
            -- a reagent of a twink's profession (S-112)
            local reagent = judge(15)
            assert(reagent.verdict == "keep" and reagent.tag == "Reagent" and reagent.alt == "Aria" and reagent.altClass == "MAGE",
                "a reagent names the twink and class: " .. tostring(reagent.tag) .. " " .. tostring(reagent.alt))
            -- a weapon of a type the twink has learned (S-300)
            local function sworder(worn, extra)
                local t = twink("Swen", "WARRIOR", worn)
                t.weapons, t.dual = { [7] = true }, false
                for k, v in pairs(extra or {}) do t[k] = v end
                return t
            end
            set(sworder({ [16] = byKey[98].link }))
            local sword = judge(21)
            assert(sword.verdict == "keep" and sword.alt == "Swen" and sword.why:find("An upgrade for Swen", 1, true),
                "a learned weapon type, better: kept for him: " .. tostring(sword.verdict .. sword.why))
            assert(judge(22).alt == nil, "a polearm he has not learned is not kept for him")
            set(sworder({ [16] = byKey[98].link }, { weapons = false }))
            assert(judge(21).alt == nil, "a twink recorded without weapon types gets no weapon")
            set(sworder({ [16] = byKey[98].link }, { weapons = { [6] = true } }))
            assert(judge(22).alt == "Swen" and judge(21).alt == nil, "a polearm kept for who learned it, a sword not")
            -- (no dual wield: the sword is weighed against slot 16 alone, gain (20 - 5) / 5)
            set(sworder({ [16] = byKey[98].link }))
            local _, _, gain = UP.AltUpgrade(byKey[21].link)
            assert(gain == 300, "one hand, gain against the main hand only: " .. tostring(gain))
            -- (dual wield and an empty off hand: any sword beats it, no gain to tell)
            set(sworder({ [16] = byKey[98].link }, { dual = true }))
            _, _, gain = UP.AltUpgrade(byKey[21].link)
            assert(gain == nil and UP.AltUpgrade(byKey[21].link) == "Swen", "dual wield: the empty off hand")
            assert(UP.AltUpgrade(byKey[29].link) == "Swen", "dual wield: an off-hand sword fits")
            set(sworder({ [16] = byKey[98].link }))
            assert(UP.AltUpgrade(byKey[29].link) == nil, "no dual wield: an off-hand sword is not for him")
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }))
            -- an item a twink's quest asks for, a bigger bag than his smallest (S-301)
            local function logged(name, extra)
                local t = twink(name, "MAGE", {})
                for k, v in pairs(extra) do t[k] = v end
                return t
            end
            local tips, bagSlots = rawget(_G, "C_TooltipInfo"), 10
            _G.C_TooltipInfo = { GetBagItem = function() return { lines = { { leftText = bagSlots .. " Slot Bag" } } } end }
            set(logged("Quin", { quests = { ["fang: 2/8"] = "Wolves" } }))
            local fang = judge(14)
            assert(fang.verdict == "keep" and fang.tag == "Quest" and fang.alt == "Quin" and fang.altClass == "MAGE"
                and fang.why:find("Quin", 1, true) and fang.why:find("Wolves", 1, true), "a quest item for a twink: " .. tostring(fang.why))
            assert(judge(14, true).alt == nil, "a soulbound quest item is not kept for a twink")
            set(logged("Quin", { smallestBag = 6 }))
            assert(judge(14).alt == nil, "no quest of his: Fang is as any item")
            local bag = judge(23)
            assert(bag.verdict == "keep" and bag.alt == "Quin" and bag.altClass == "MAGE" and bag.why == "A bigger bag for Quin",
                "a bigger bag for a twink: " .. tostring(bag.why))
            bagSlots = 6
            assert(judge(23).alt == nil, "a bag as large as his smallest is no gain")
            bagSlots = 10
            set(logged("Quin", { smallestBag = 12 }))
            assert(judge(23).alt == nil, "a bag smaller than his smallest")
            set(logged("Quin", { smallestBag = 8 }), logged("Bora", { smallestBag = 6 }))
            assert(judge(23).alt == "Bora", "the twink with the smallest bag gets it")
            set(logged("Quin", {}))
            assert(judge(23).alt == nil, "a twink without bag data is skipped")
            _G.C_TooltipInfo = tips
            set(twink("Aria", "MAGE", { [5] = byKey[98].link }))
            -- the marks on the bag slots
            local J = IF.Junk
            if J and J.RefreshBags then
                local made = {}
                local function button(slot)
                    local b = Frame()
                    b.GetBagID, b.GetID = function() return 0 end, function() return slot end
                    b.CreateTexture = function(self) local t = Frame(nil, self); made[slot] = made[slot] or {}; table.insert(made[slot], t); return t end
                    b.CreateFontString = function(self) local t = Frame(nil, self); made[slot] = made[slot] or {}; table.insert(made[slot], t); return t end
                    return b
                end
                local buttons = { button(1), button(2) }
                local frame = Frame()
                frame:Show()
                frame.EnumerateValidItems = function()
                    return function(_, last) if (last or 0) < #buttons then return (last or 0) + 1, buttons[(last or 0) + 1] end end
                end
                local savedIcons = IV.Settings().icons
                IV.Settings().icons = true
                local bagButtons = IF.BagButtons
                IF.BagButtons = function(f) local it, s, c = f:EnumerateValidItems(); return it, s, c end
                local update = Up(J.RefreshBags, "UpdateCoins", 0)
                itemID, bound = 11, false
                IV.Changed()
                UP.Refresh()
                local run = pcall(update, frame)
                IF.BagButtons, IV.Settings().icons = bagButtons, savedIcons
                assert(run, "UpdateCoins ran")
                local dot, letter = made[1] and made[1][1], made[1] and made[1][2]
                assert(dot and dot.__shown and letter and letter.__shown and letter.__text == "A", "the twink's slot shows a dot with his initial")
                assert(not made[1][3], "no coin on the twink's slot")
                local coin = made[2] and made[2][1]
                assert(coin and coin.__shown and not made[2][2], "a junk slot shows the coin and no dot")
            end
            -- what is stored of the character playing
            GetInventoryItemLink = function(_, slot) return "L" .. slot end
            IF.db.charSkills = {}
            local known, dual = rawget(_G, "IsPlayerSpell"), rawget(_G, "CanDualWield")
            local numSlots, log = C_Container.GetContainerNumSlots, {}
            for _, k in ipairs({ "GetNumQuestLogEntries", "GetInfo", "GetQuestObjectives" }) do log[k] = C_QuestLog[k] end
            _G.IsPlayerSpell, _G.CanDualWield = function(id) return id == 201 end, function() return true end
            C_Container.GetContainerNumSlots = function(b) return b == 3 and 0 or 8 + b end
            C_QuestLog.GetNumQuestLogEntries = function() return 1 end
            C_QuestLog.GetInfo = function() return { questID = 1, title = "Wolves" } end
            C_QuestLog.GetQuestObjectives = function() return { { type = "item", text = "Fang: 2/8" } } end
            -- (a logout writes it down too)
            IF.db.charSkills = {}
            fire("PLAYER_LOGOUT")
            local me = IF.db.charSkills["Realm-Player"]
            assert(me.full == GD.FullName("player"), "the full name is stored")
            _G.IsPlayerSpell, _G.CanDualWield = known, dual
            C_Container.GetContainerNumSlots = numSlots
            for k, v in pairs(log) do C_QuestLog[k] = v end
            assert(me and me.quests["fang: 2/8"] == "Wolves", "the open quests' items are stored at logout")
            assert(me.smallestBag == 0, "the smallest bag: an empty bag slot is 0")
            assert(me.weapons[7] and not me.weapons[6] and me.dual == true, "weapon types and dual wield are stored")
            assert(me and me.class == "MAGE" and me.level == 60, "class and level are stored")
            assert(me.worn[1] == "L1" and me.worn[15] == "L15" and me.worn[4] == "L4" and me.worn[16] == "L16" and me.worn[19] == "L19" and me.worn[20] == nil, "slots 1 to 19 are stored")
        end)
        GD.PlayerSkills, C_Item.GetItemInfoInstant = savedSkills, savedInstant
        GD.ItemQuests, GD.QuestOpen, GD.SoldByVendor, GD.Recipes = unpack(saved, 1, 4)
        C_Container.GetContainerItemInfo, C_Item.GetItemInfo, C_Item.GetItemStats = saved[5], saved[6], saved[7]
        _G.GetInventoryItemLink, IF.db.charSkills, IV.Settings().alts = saved[8], saved[9], saved[10]
        IV.Changed()
        UP.Refresh()
        if not ok then error(e, 0) end
    end },
    -- (S-191: our settings panel open stands for a game window, but never in combat)
    { name = "B.InGame with the settings panel open", fn = function()
        local IF = rawget(_G, "ImprovedForever")
        local B = IF and IF.Binds
        if not (B and B.InGame and IF.Menu and IF.Menu.IsOpen) then return end
        local isOpen = IF.Menu.IsOpen
        local ok, e = pcall(function()
            IF.Menu.IsOpen = function() return true end
            assert(B.InGame() == false, "InGame must be false with the panel open")
            fire("PLAYER_REGEN_DISABLED")
            assert(B.InGame() == true, "InGame must stay true in combat with the panel open")
            fire("PLAYER_REGEN_ENABLED")
            IF.Menu.IsOpen = function() return false end
            assert(B.InGame() ~= false or not GamepadSharedUtility, "InGame must come back with the panel closed")
        end)
        IF.Menu.IsOpen = isOpen
        fire("PLAYER_REGEN_ENABLED")
        if not ok then error(e, 0) end
    end },
}

---------------------------------------------------------------------------
-- The Panel's blocks and look (S-239)
---------------------------------------------------------------------------
-- fn(IF, P, Set, Block): Set(table, key, value) is put back after, Block(key) the panel's block
local function PanelRig(fn)
    local IF = rawget(_G, "ImprovedForever")
    local P = IF and IF.Panel
    if not (P and P.Blocks and P.QuestXP) then return end
    local undo = {}
    local function Set(t, k, v)
        undo[#undo + 1] = { t, k, rawget(t, k) }
        rawset(t, k, v)
    end
    local function Block(key)
        for _, b in ipairs(P.Blocks()) do
            -- (its line, nil when the block shows nothing: a frame stand-in's unset field isn't nil)
            if b.def.key == key then return { value = b.live and b.value or nil } end
        end
        error("no block " .. key)
    end
    Set(_G, "BreakUpLargeNumbers", tostring)
    Set(_G, "GameRulesUtil", {})
    Set(_G, "UnitLevel", function() return 10 end)
    Set(_G, "UnitXP", function() return 1000 end)
    Set(_G, "UnitXPMax", function() return 5000 end)
    Set(_G, "GetXPExhaustion", function() return nil end)
    Set(IF.charDB, "xpSession", nil)
    Set(P.Settings(), "hidden", {})
    Set(P.Settings(), "order", {})
    local ok, e = pcall(fn, IF, P, Set, Block)
    for i = #undo, 1, -1 do rawset(undo[i][1], undo[i][2], undo[i][3]) end
    P.Refresh()
    if not ok then error(e, 0) end
end

CHECKS[#CHECKS + 1] = { name = "panel: quest experience sums the finished quests only", fn = function()
    PanelRig(function(_, P, Set, Block)
        local log = { { isHeader = true }, { questID = 11, title = "Done" }, { questID = 12, title = "Open" } }
        local xp = { [11] = 300, [12] = 9000 }
        local ql = C_QuestLog
        Set(ql, "GetNumQuestLogEntries", function() return #log, 1 end)
        Set(ql, "GetInfo", function(i) return log[i] end)
        Set(ql, "IsComplete", function(id) return id == 11 end)
        Set(ql, "ReadyForTurnIn", function() return false end)
        Set(_G, "GetQuestLogRewardXP", function(id) return xp[id] end)
        fire("QUEST_LOG_UPDATE")
        local value = Block("questxp").value
        assert(value and value:find("Quests +300", 1, true), "the sum is not the finished quest's alone: " .. tostring(value))
        assert(not value:find("level up"), "level up marked though 1000 + 300 < 5000")
        -- (the level reached exactly: 4700 + 300 == 5000; one short of it: none)
        Set(_G, "UnitXP", function() return 4700 end)
        fire("PLAYER_XP_UPDATE")
        assert(Block("questxp").value:find("level up"), "no level up mark at cur + sum == max")
        Set(_G, "UnitXP", function() return 4699 end)
        fire("PLAYER_XP_UPDATE")
        assert(not Block("questxp").value:find("level up"), "level up marked one point short")
        Set(ql, "IsComplete", function() return false end)
        fire("QUEST_LOG_UPDATE")
        assert(Block("questxp").value == nil, "shown with no finished quest")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "panel: time to level needs gained experience, counts a level up", fn = function()
    PanelRig(function(IF, P, Set, Block)
        local now, cur, max = 1000, 1000, 5000
        Set(_G, "time", function() return now end)
        Set(_G, "UnitXP", function() return cur end)
        Set(_G, "UnitXPMax", function() return max end)
        fire("PLAYER_ENTERING_WORLD", true, false)
        assert(Block("leveltime").value == nil, "shown with no experience gained")
        now, cur = now + 3600, 2000
        fire("PLAYER_XP_UPDATE")
        assert(IF.charDB.xpSession.gained == 1000, "gained " .. tostring(IF.charDB.xpSession.gained))
        assert(Block("leveltime").value == "3h 0m", "time to level " .. tostring(Block("leveltime").value))
        -- (the level's last 3000, then 100 of the next one)
        cur, max = 100, 6000
        fire("PLAYER_XP_UPDATE")
        assert(IF.charDB.xpSession.gained == 4100, "level up counted " .. tostring(IF.charDB.xpSession.gained))
        -- (a /reload keeps the session; a new login starts it again)
        fire("PLAYER_ENTERING_WORLD", false, true)
        assert(IF.charDB.xpSession.gained == 4100, "a reload ended the session")
        fire("PLAYER_ENTERING_WORLD", true, false)
        assert(Block("leveltime").value == nil, "a login kept the session")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "panel: weapon skill shows the lowest worn under its most", fn = function()
    PanelRig(function(IF, P, Set, Block)
        local item = { [16] = 101, [17] = 102 }
        local subclass = { [101] = 7, [102] = 15 }   -- sword (line 43), dagger (line 173)
        local lines = { [43] = { 150, 300, "Swords" }, [173] = { 100, 300, "Daggers" } }
        Set(_G, "GetInventoryItemID", function(_, slot) return item[slot] end)
        Set(_G, "GetInventoryItemTexture", function(_, slot) return 100 + slot end)
        local class = { [103] = 4 }   -- armor (a shield, subclass 6) maps to no weapon skill
        Set(C_Item, "GetItemInfoInstant", function(id) return id, nil, nil, nil, nil, class[id] or 2, subclass[id] end)
        Set(_G, "C_SkillInfo", { GetSkillLineInfoByID = function(id)
            local l = lines[id]
            return l and { rank = l[1], maxRank = l[2], skillName = l[3] }
        end })
        item[18], subclass[103] = 103, 6
        lines[229] = { 1, 300, "Polearms" }
        fire("SKILL_LINES_CHANGED")
        local skill = P.WeaponSkill()
        assert(skill and skill[1] == "Daggers" and skill[2] == 100 and skill[4] == 117, "lowest worn not shown")
        assert(Block("weaponskill").value == "Daggers 100 / 300", "text " .. tostring(Block("weaponskill").value))
        lines[173][1] = 300
        fire("SKILL_LINES_CHANGED")
        assert(P.WeaponSkill()[1] == "Swords", "a skill at its most still counted")
        lines[43][1] = 300
        fire("SKILL_LINES_CHANGED")
        assert(P.WeaponSkill() == nil and Block("weaponskill").value == nil, "shown with every skill at its most")
        -- (GD.SkillLine, also Fishing's: by the list when the ID read finds nothing)
        Set(_G, "C_SkillInfo", { GetNumSkillLines = function() return 1 end,
            GetSkillLineInfo = function() return { skillID = 356, name = "Fishing", rank = 7, maxRank = 9 } end })
        local rank, most = IF.GameData.SkillLine(356, "Fishing")
        assert(rank == 7 and most == 9, "the skill line wasn't read by the list")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "panel: layout, margins, diamonds, overlap, height", fn = function()
    PanelRig(function(IF, P, Set)
        local TEXT = {
            xp = "Level 60  1,234,567 / 1,234,567  (1,234,567 to go)  |cff4fa3ff+1,234,567 rested|r |cff4fa3ff(full)|r",
            questxp = "Quests +12,345 |cff5fd35flevel up|r", leveltime = "12h 59m",
            weaponskill = "Two-Handed Maces 299 / 300",
            money = "123456g 99s 99c  |cff5fd35f+12345g 99s 99c|r", gear = "|cffff4040100%|r",
        }
        local blocks = P.Blocks()
        P.Settings().hidden.loot = true   -- (the Loot module's field has its own check)
        assert(#blocks == (IF.Loot and 7 or 6), "expected " .. (IF.Loot and 7 or 6) .. " blocks, got " .. #blocks)
        for _, b in ipairs(blocks) do
            Set(b.def, "text", function() return TEXT[b.def.key] end)
            Set(b.text, "GetStringWidth", function(self)
                return #((self.__text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6
            end)
            Set(b, "SetPoint", function(self, point, _, _, x, y) self.__pt = { point = point, x = x, y = y } end)
        end
        local saved = rawget(UIParent, "__w")
        UIParent.__w = 1920   -- (wide: every diamond made, to be recorded below)
        P.Refresh()
        for _, d in ipairs(P.diamonds) do Set(d, "SetPoint", function(self, _, _, point, x, y) self.__pt = { point = point, x = x, y = y } end) end
        local MARGIN, GAP = 24, 12   -- (2 x and 1 x the stand-in's font size, 12)
        local function Run(width)
            UIParent.__w = width
            P.Layout()
            -- (the diamonds made now are the ones set above, or new: recorded as they are placed)
            local shown, h = {}, nil
            for _, b in ipairs(blocks) do
                if b:IsShown() then
                    local p = b.__pt
                    local right = p.point == "RIGHT" and width + p.x or p.x + b:GetWidth()
                    shown[#shown + 1] = { b = b, left = right - b:GetWidth(), right = right, y = p.y, side = b.def.side or "left" }
                    h = b:GetHeight()
                end
            end
            table.sort(shown, function(a, c) return a.left < c.left end)
            return shown, h
        end
        local function Diamonds(width)
            local list = {}
            for _, d in ipairs(P.diamonds) do
                if d:IsShown() and d.__pt then
                    list[#list + 1] = d.__pt.point == "RIGHT" and width + d.__pt.x or d.__pt.x
                end
            end
            return list
        end
        for _, width in ipairs({ 1920, 1365, 1229, 600 }) do
            local shown, h = Run(width)
            local at = "at " .. width .. ": "
            assert(#shown >= 2, at .. "fewer than two blocks")
            local sameSide, seen = 0, {}
            for i, s in ipairs(shown) do
                assert(s.left >= MARGIN, at .. s.b.def.key .. " passes the left margin")
                assert(s.right <= width - MARGIN, at .. s.b.def.key .. " passes the right margin")
                local nxt = shown[i + 1]
                if nxt then
                    assert(s.right <= nxt.left, at .. s.b.def.key .. " overlaps " .. nxt.b.def.key)
                    if s.side == nxt.side then
                        sameSide = sameSide + 1
                        assert(nxt.left - s.right >= 2 * GAP, at .. "no room for a diamond")
                    else
                        assert(nxt.left - s.right >= GAP, at .. "left and right groups closer than a gap")
                    end
                end
                seen[s.side] = (seen[s.side] or 0) + 1
            end
            assert(seen.right == 2, at .. "the right group was hidden or lost")
            -- (diamonds: one in each gap between neighbours of a side, none else)
            local diamonds = Diamonds(width)
            assert(#diamonds == sameSide, at .. #diamonds .. " diamonds for " .. sameSide .. " gaps")
            for _, c in ipairs(diamonds) do
                local inGap
                for i = 1, #shown - 1 do
                    if shown[i].side == shown[i + 1].side and c > shown[i].right and c < shown[i + 1].left then inGap = true end
                end
                assert(inGap, at .. "a diamond outside the gaps of one side")
            end
            -- (the content's edges: first at the left margin, last at the right one)
            local first, last = shown[1], shown[#shown]
            assert(seen.left == nil or first.left == MARGIN, at .. "left blocks don't start at the margin: " .. first.left)
            assert(last.right == width - MARGIN, at .. "right blocks don't end at the margin: " .. last.right)
            -- (height: the row, its padding and the golden line, none crossing the line)
            local bar = shown[1].b:GetParent()
            local lineH, H = 2 * shown[1].y, bar:GetHeight()
            for _, s in ipairs(shown) do
                assert(H / 2 + s.y - h / 2 >= lineH, at .. "a block's bottom reaches the golden line")
                assert(s.y + h / 2 <= H / 2, at .. "a block's top passes the bar")
            end
            assert(H >= 16 + lineH, at .. "bar " .. H .. " lower than icon and line")
            if width == 1920 then
                assert(#shown == 6, "all six blocks fit 1920 px: " .. #shown)
            end
            if width == 600 then
                assert(#shown < 6, "nothing dropped at 600 px")
            end
        end
        UIParent.__w = saved
    end)
end }

CHECKS[#CHECKS + 1] = { name = "panel: Move swaps only within a side", fn = function()
    PanelRig(function(_, P)
        local function Keys(side)
            local k = {}
            for _, b in ipairs(P.Blocks(side)) do
                if b.def.key ~= "loot" then k[#k + 1] = b.def.key end   -- (the Loot module's field has its own check)
            end
            return table.concat(k, ",")
        end
        assert(Keys("left") == "xp,questxp,leveltime,weaponskill", "left " .. Keys("left"))
        assert(Keys("right") == "money,gear", "right " .. Keys("right"))
        P.Move("weaponskill", 1)   -- (money follows it in the whole list: not swapped)
        assert(Keys("left") == "xp,questxp,leveltime,weaponskill" and Keys("right") == "money,gear",
            "weaponskill went past its side: " .. Keys("left") .. " | " .. Keys("right"))
        P.Move("money", -1)
        P.Move("xp", 1)
        assert(Keys("left") == "questxp,xp,leveltime,weaponskill", "xp later: " .. Keys("left"))
        P.Move("gear", -1)
        assert(Keys("right") == "gear,money", "gear earlier: " .. Keys("right"))
        P.Move("weaponskill", -1)
        assert(Keys("left") == "questxp,xp,weaponskill,leveltime", "weaponskill earlier: " .. Keys("left"))
    end)
end }

-- (S-308: the Loot module's counting, driven through its event handler with the game's calls stubbed)
local function LootRig(body)
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Loot) then return end
    local names = { "GetRealZoneText", "GetSubZoneText", "IsFishingLoot", "GetLootSourceInfo", "IsResting", "GetTime",
        "MailFrame", "UnitIsDead", "UnitIsPlayer", "UnitExists" }
    local was = {}
    for i, n in ipairs(names) do was[i] = rawget(_G, n) end
    local wasInfo, wasDb, wasChar, wasLedger = C_Item.GetItemInfo, IF.db.loot, IF.charDB.loot, IF.db.ledger
    local wasAuction = Up(IF.ItemValue.UseAuction, "auction", 0)
    local f = { now = 1000, items = {}, zone = "Westfall" }
    function f.Link(id) return ("|cnIQ1:|Hitem:%d::::::::|h[Item %d]|h|r"):format(id, id) end
    function f.Loot(id, ...) IF.Loot.Handle("CHAT_MSG_LOOT", "You receive loot: " .. f.Link(id), ...) end
    function f.Day(ago) return date("%Y-%m-%d", time({ year = tonumber(date("%Y")), month = tonumber(date("%m")),
        day = tonumber(date("%d")) - ago, hour = 12 })) end
    local ok, e = pcall(function()
        IF.db.loot, IF.charDB.loot, IF.db.ledger = nil, nil, nil
        rawset(_G, "GetRealZoneText", function() return f.zone end)
        rawset(_G, "GetSubZoneText", function() return "Sentinel Hill" end)
        rawset(_G, "IsFishingLoot", function() return false end)
        rawset(_G, "GetLootSourceInfo", function() return "Creature-0-1" end)
        rawset(_G, "IsResting", function() return false end)
        rawset(_G, "GetTime", function() return f.now end)
        rawset(_G, "MailFrame", { IsShown = function() return false end })
        C_Item.GetItemInfo = function(id)
            local i = f.items[id] or { sell = 10, q = 1, bind = 0 }
            return "Item", nil, i.q, nil, nil, nil, nil, nil, nil, nil, i.sell, nil, nil, i.bind
        end
        IF.ItemValue.UseAuction(nil)
        body(f, IF, IF.Loot)
    end)
    for i, n in ipairs(names) do rawset(_G, n, was[i]) end
    C_Item.GetItemInfo, IF.db.loot, IF.charDB.loot, IF.db.ledger = wasInfo, wasDb, wasChar, wasLedger
    IF.ItemValue.UseAuction(wasAuction)
    if not ok then error(e, 0) end
end

-- (S-311: the task lists' keys, at the vendor and the auction house; two tasks put in the character's
-- list, the clock and the vendor's Buy stubbed, all put back after)
local function TaskRig(body)
    local IF = rawget(_G, "ImprovedForever")
    local TK, VT, TT = IF and IF.Tasks, IF and IF.VendorTasks, IF and IF.AuctionTasks
    if not (TK and VT and TT and VT.tasks) then return end
    local wasTasks, wasTime, wasBuy, wasPad = IF.charDB.tasks, rawget(_G, "GetTime"), VT.Buy, IF.Input.Pad
    local now = 1000
    local function Task(id, name)
        return { recipeID = id, name = name, icon = 1, count = 5, made = 1, reagents = { { itemID = 2589, per = 2 } } }
    end
    local ok, e = pcall(function()
        rawset(_G, "GetTime", function() return now end)
        IF.charDB.tasks = { Task(1, "First"), Task(2, "Second") }
        IF.Input.Pad = function() return true end
        local list = VT.tasks
        list:Refresh()
        body(IF, TK, VT, TT, list, function(dt) now = now + dt end, Task)
    end)
    TK.CloseMenu()
    TK.DropRemove()
    IF.charDB.tasks, VT.Buy, IF.Input.Pad = wasTasks, wasBuy, wasPad
    rawset(_G, "GetTime", wasTime)
    if not ok then error(e, 0) end
end

CHECKS[#CHECKS + 1] = { name = "tasks: X held removes the picked task, a short press nothing", fn = function()
    TaskRig(function(_, TK, VT, TT, list, wait, Task)
        TT.Build(CreateFrame("Frame"))
        local function Hold(press, release, seconds)
            assert(press("X"), "X was not taken")
            wait(seconds)
            TK.TickRemove()
            release("X")
            assert(TK.RemoveProgress() == 0, "the bar kept running after X was let go")
        end
        -- the vendor's list: the picked task is the first one's
        assert(list:Pick(2) or list:Picked(), "no task picked")
        local first = list:Picked()
        assert(first and first.name == "First", "picked " .. tostring(first and first.name))
        Hold(function(n) return list:Press(n) end, function(n) list:Release(n) end, 0.5)
        assert(#TK.Tasks() == 2, "a short press removed a task")
        Hold(function(n) return list:Press(n) end, function(n) list:Release(n) end, 1.3)
        assert(#TK.Tasks() == 1 and TK.Tasks()[1].name == "Second", "a long hold did not remove the picked task")
        -- the auction house's tab, the tasks' column
        table.insert(TK.Tasks(), Task(3, "Third"))
        TT.Render()
        TT.StickSide(-1)
        TT.StickStep(1)
        Hold(function(n) return TT.Press(n) end, function(n) TT.Release(n) end, 0.5)
        assert(#TK.Tasks() == 2, "a short press at the auction house removed a task")
        Hold(function(n) return TT.Press(n) end, function(n) TT.Release(n) end, 1.3)
        assert(#TK.Tasks() == 1, "a long hold at the auction house removed nothing")
        -- (another key while holding: kept)
        assert(TT.Press("X"))
        wait(0.5)
        assert(TK.RemoveProgress() > 0, "no hold running")
        TT.Press("A")
        assert(TK.RemoveProgress() == 0, "another key left the hold running")
        wait(1)
        TK.TickRemove()
        assert(#TK.Tasks() == 1, "another key did not drop the hold")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "tasks: Y opens the menu, a new quantity changes what is missing", fn = function()
    TaskRig(function(_, TK, VT, _, list)
        list:Pick(2)
        assert(list:Picked(), "no task picked")
        local task = list:Picked()
        local before = TK.NeedsFor(task)[1].missing
        local told = 0
        TK.OnMenu(function() told = told + 1 end)
        assert(list:Press("Y") and TK.MenuState() == "menu", "Y did not open the menu")
        assert(told == 1, "the menu's listeners were not told it opened: " .. told)
        assert(list:Press("A") and TK.MenuState() == "qty", "A did not open the quantity")
        list:Press("RIGHT")
        list:Press("RIGHT")
        list:Press("A")
        assert(TK.MenuState() == nil, "the menu stayed open")
        assert(task.count == task.made + 4 + 2, "count " .. task.count)
        assert(TK.NeedsFor(task)[1].missing == before + 4, "missing " .. TK.NeedsFor(task)[1].missing)
    end)
end }

CHECKS[#CHECKS + 1] = { name = "tasks: the vendor's Y buys all in its items column, a right-click opens the menu", fn = function()
    TaskRig(function(IF, TK, VT, _, list)
        local catcher
        for _, f in ipairs(frames) do
            local fn = f.__scripts and f.__scripts.OnGamePadButtonDown
            if fn and debug.getinfo(fn).source:find("VendorTasks") then catcher = f end
        end
        assert(catcher, "no vendor catcher")
        local bought = {}
        VT.Buy = function(all) bought[#bought + 1] = all end
        VT.column = "items"
        list:Pick(2)
        assert(list:Picked(), "no task picked")
        catcher.__scripts.OnGamePadButtonDown(catcher, "PAD4")
        assert(bought[1] == true and TK.MenuState() == nil, "Y in the items' column did not buy all")
        local row = list.rows[2]
        assert(row, "no task row")
        row.index = 2
        row.__scripts.OnClick(row, "RightButton")
        assert(TK.MenuState() == "menu", "a right-click did not open the menu")
        catcher.__scripts.OnGamePadButtonUp(catcher, "PAD2")
        assert(TK.MenuState() == nil, "B did not close the menu")
    end)
end }

-- (S-312: the profession window's task window; a stand-in ProfessionsFrame the window hooks, the profession's
-- recipes 1 and 2, tasks for recipes 1, 2 and 9, Show and Hide running the scripts as the game's do; all put back)
local function ProfRig(body)
    local IF = rawget(_G, "ImprovedForever")
    local PT, TK = IF and IF.ProfessionTasks, IF and IF.Tasks
    if not (PT and TK) then return end
    local win = PT.win
    local was = { frame = rawget(_G, "ProfessionsFrame"), api = rawget(_G, "C_TradeSkillUI"), tasks = IF.charDB.tasks,
        act = TK.Act, show = rawget(win, "Show"), hide = rawget(win, "Hide") }
    local function Run(f, name) local fn = f.__scripts[name] if fn then fn(f) end end
    local function Script(f)
        rawset(f, "Show", function(self) self.__shown = true Run(self, "OnShow") end)
        rawset(f, "Hide", function(self)
            local shown = self.__shown
            self.__shown = false
            if shown then Run(self, "OnHide") end
        end)
    end
    local st
    local ok, e = pcall(function()
        local frame = CreateFrame("Frame")
        Script(frame)
        Script(win)
        frame.__shown = true
        rawset(_G, "ProfessionsFrame", frame)
        -- (st: what the rig's profession API answers; a body changes it to play a profession switch)
        st = { ids = { 1, 2 }, id = 171, name = "Alchemy", changing = false, linked = false, guild = false }
        rawset(_G, "C_TradeSkillUI", { GetAllRecipeIDs = function() return st.ids end,
            GetBaseProfessionInfo = function() return { professionName = st.name, professionID = st.id } end,
            IsDataSourceChanging = function() return st.changing end,
            IsTradeSkillLinked = function() return st.linked end,
            IsTradeSkillGuild = function() return st.guild end })
        local function Task(id, made)
            return { recipeID = id, name = "T" .. id, icon = 1, count = 5, made = made or 1, reagents = { { itemID = 2589, per = 2 } } }
        end
        IF.charDB.tasks = { Task(1), Task(2, 5), Task(9) }
        win.__shown = false
        PT.Hook()
        body(IF, TK, PT, frame, Task, st)
    end)
    TK.CloseMenu()
    win.__shown = false
    IF.charDB.tasks, TK.Act = was.tasks, was.act
    rawset(_G, "ProfessionsFrame", was.frame)
    rawset(_G, "C_TradeSkillUI", was.api)
    rawset(win, "Show", was.show)
    rawset(win, "Hide", was.hide)
    PT.switch.focus = "ours"
    if not ok then error(e, 0) end
end

local function ProfCatcher()
    for _, f in ipairs(frames) do
        local fn = f.__scripts and f.__scripts.OnGamePadButtonDown
        if fn and debug.getinfo(fn).source:find("ProfessionTasks") then return f end
    end
end

-- S-364: Add Task under the task window while there's room, else beside the
-- profession window; a task window opened after it still stands beside that.
-- The screen and the windows' places are set for each check, and put back.
do
    local function Fake(f, place)
        for k, v in pairs(place) do rawset(f, k, function() return v end) end
        return function() for k in pairs(place) do rawset(f, k, nil) end end
    end
    local function Show(f) f:Show() f.__scripts.OnShow(f) end
    local function Hide(f) f:Hide() f.__scripts.OnHide(f) end

    local function Rig(body)
        local panel = rawget(_G, "ImprovedForeverTask")
        if not panel then return end
        ProfRig(function(IF, TK, PT, prof)
            local gamepadMode, undo = rawget(_G, "GamepadMode"), {}
            local function Put(f, place) undo[#undo + 1] = Fake(f, place) end
            rawset(UIParent, "GetTop", function() return 1000 end)
            rawset(UIParent, "GetWidth", function() return 1600 end)
            local ok, e = pcall(body, { IF = IF, win = PT.win, prof = prof, panel = panel, Put = Put })
            if panel:IsShown() then Hide(panel) end
            if PT.win:IsShown() then PT.win:Hide() end
            -- (the profession window closing clears the task window's "closed by the player", as in game)
            prof:Hide()
            for _, u in ipairs(undo) do u() end
            rawset(_G, "GamepadMode", gamepadMode)
            rawset(UIParent, "GetTop", nil)
            rawset(UIParent, "GetWidth", nil)
            if not ok then error(e, 0) end
        end)
    end

    CHECKS[#CHECKS + 1] = { name = "add task: under the task window 10 down, following it as it grows", fn = function()
        Rig(function(R)
            local win, panel = R.win, R.panel
            R.Put(win, { GetLeft = 300, GetBottom = 500, GetTop = 600, GetRight = 588 })
            win:Show()
            Show(panel)
            local _, _, _, x, y = panel:GetPoint(1)
            assert(x == 300 and y == -510, "not under the task window: " .. tostring(x) .. ", " .. tostring(y))
            R.Put(win, { GetBottom = 450 })
            R.IF.Focus.Place(panel)
            _, _, _, x, y = panel:GetPoint(1)
            assert(x == 300 and y == -560, "did not follow the task window down: " .. tostring(y))
            assert(1000 + y <= 450 - 10, "overlaps the task window")
        end)
    end }

    CHECKS[#CHECKS + 1] = { name = "add task: beside the profession window without a task window, right of a long one", fn = function()
        Rig(function(R)
            local win, panel, prof = R.win, R.panel, R.prof
            R.Put(prof, { GetLeft = 300, GetBottom = 500, GetTop = 600, GetRight = 500 })
            rawset(_G, "GamepadMode", { FrameControlsManager = { shownFrames = { prof } } })
            Show(panel)
            local _, _, _, x, y = panel:GetPoint(1)
            assert(x == 532 and y == -116, "not beside the profession window: " .. tostring(x) .. ", " .. tostring(y))
            Hide(panel)
            R.Put(win, { GetLeft = 300, GetBottom = 150, GetTop = 600, GetRight = 588 })
            win:Show()
            Show(panel)
            _, _, _, x, y = panel:GetPoint(1)
            assert(x == 620 and y == -116, "not right of the long task window: " .. tostring(x) .. ", " .. tostring(y))
        end)
    end }

    CHECKS[#CHECKS + 1] = { name = "add task: a task window opened after it still stands beside the profession window", fn = function()
        Rig(function(R)
            local win, panel, prof = R.win, R.panel, R.prof
            R.Put(prof, { GetLeft = 300, GetBottom = 500, GetTop = 600, GetRight = 500 })
            rawset(_G, "GamepadMode", { FrameControlsManager = { shownFrames = { prof } } })
            Show(panel)
            win:Show()
            local _, _, _, x = win:GetPoint(1)
            assert(x == 532, "the task window not beside the profession window: " .. tostring(x))
        end)
    end }

    CHECKS[#CHECKS + 1] = { name = "add task: a task window too long to go over opened after it, it stands right of that one", fn = function()
        Rig(function(R)
            local win, panel, prof = R.win, R.panel, R.prof
            R.Put(prof, { GetLeft = 300, GetBottom = 500, GetTop = 600, GetRight = 500 })
            rawset(_G, "GamepadMode", { FrameControlsManager = { shownFrames = { prof } } })
            Show(panel)
            R.Put(win, { GetLeft = 300, GetBottom = 150, GetTop = 600, GetRight = 588 })
            win:Show()
            R.IF.Focus.Place(panel)
            local _, _, _, x, y = panel:GetPoint(1)
            assert(x == 620 and y == -116, "not right of the task window: " .. tostring(x) .. ", " .. tostring(y))
        end)
    end }
end

CHECKS[#CHECKS + 1] = { name = "profession tasks: only the open profession's, the last removed closes it", fn = function()
    ProfRig(function(IF, TK, PT)
        PT.Update()
        assert(PT.win:IsShown(), "the window did not open")
        local list = PT.list
        assert(#list.lines == 2 and list.lines[1].task.recipeID == 1 and list.lines[2].task.recipeID == 2,
            "lines " .. #list.lines)
        -- (a finished task stays in, as done)
        local _, line = PT.Text(list.lines[2].task)
        assert(line:find("done"), "the finished task reads " .. line)
        TK.Remove(TK.Tasks()[1])
        TK.Remove(TK.Tasks()[1])
        assert(not PT.win:IsShown(), "the last task removed did not close it")
        PT.Update()
        assert(not PT.win:IsShown(), "opened with no task of the profession")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "profession tasks: A crafts the picked task, B closes until the window opens again", fn = function()
    ProfRig(function(IF, TK, PT, frame)
        local acted = {}
        TK.Act = function(t) acted[#acted + 1] = t.recipeID end
        PT.Update()
        local catcher = ProfCatcher()
        assert(catcher, "no catcher")
        local function Press(key)
            PT.switch.focus = "ours"
            catcher.__scripts.OnGamePadButtonDown(catcher, key)
            catcher.__scripts.OnGamePadButtonUp(catcher, key)
        end
        Press("PAD1")
        assert(acted[1] == 1, "A acted on " .. tostring(acted[1]))
        Press("PADDDOWN")
        Press("PAD1")
        assert(acted[2] == 2, "after Down A acted on " .. tostring(acted[2]))
        Press("PAD2")
        assert(not PT.win:IsShown(), "B did not close it")
        PT.Update()
        assert(not PT.win:IsShown(), "it opened again after B")
        frame:Hide()
        frame:Show()
        assert(PT.win:IsShown(), "it did not open with the profession window again")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "profession tasks: A opens the recipe and says the amount, the game's amount box is never written", fn = function()
    ProfRig(function(IF, TK, PT, frame, Task)
        local opened, written, said, shown = {}, 0, {}, 7
        local page = CreateFrame("Frame")
        page.__shown = true
        rawset(page, "SchematicForm", { GetRecipeInfo = function() return { recipeID = shown } end })
        rawset(page, "CreateMultipleInputBox", { SetValue = function() written = written + 1 end })
        rawset(frame, "CraftingPage", page)
        C_TradeSkillUI.OpenRecipe = function(id) opened[#opened + 1] = id; shown = id end
        C_TradeSkillUI.GetCraftableCount = function() return 3 end
        C_TradeSkillUI.GetRemainingRecasts = function() return 0 end
        local print = IF.Print
        IF.Print = function(msg) said[#said + 1] = msg end
        local ok, e = pcall(function()
            TK.Act(TK.Tasks()[1])
            assert(#opened == 1 and opened[1] == 1, "opened " .. table.concat(opened, ","))
            assert(#said == 1 and said[1]:find("amount to 3"), "said " .. tostring(said[1]))
            TK.Act(TK.Tasks()[1])
            assert(#opened == 1, "the recipe shown was opened again")
            for _, f in ipairs(frames) do
                local fn = f.__scripts and f.__scripts.OnUpdate
                if fn and debug.getinfo(fn).source:find("/Tasks%.lua") then fn(f, 1) end
            end
            assert(written == 0, "the game's amount box was written")
            TK.Act(Task(2, 5))
            assert(opened[2] == 2 and #said == 2, "a done task: opened " .. tostring(opened[2]) .. ", said " .. #said)
        end)
        IF.Print = print
        if not ok then error(e, 0) end
    end)
end }

local function ProfEvent(event)
    for _, f in ipairs(frames) do
        local fn = f.__scripts and f.__scripts.OnEvent
        if fn and f.__events and f.__events.TRADE_SKILL_CLOSE and debug.getinfo(fn).source:find("ProfessionTasks") then
            return fn(f, event)
        end
    end
    error("no profession tasks event frame")
end

CHECKS[#CHECKS + 1] = { name = "profession tasks: a profession switch swaps the tasks only after the data source settled", fn = function()
    ProfRig(function(IF, TK, PT, frame, _, st)
        PT.Update()
        assert(#PT.list.lines == 2, "lines " .. #PT.list.lines)
        st.changing, st.ids, st.id = true, { 9 }, 164
        ProfEvent("TRADE_SKILL_LIST_UPDATE")
        assert(PT.win:IsShown() and #PT.list.lines == 2 and PT.list.lines[1].task.recipeID == 1,
            "the tasks changed while the data source was changing")
        st.changing = false
        ProfEvent("TRADE_SKILL_LIST_UPDATE")
        assert(#PT.list.lines == 1 and PT.list.lines[1].task.recipeID == 9, "the tasks did not swap after it settled")
        -- (closed by the player for one profession: another profession shows it again)
        PT.win:Hide()
        PT.Update()
        assert(not PT.win:IsShown(), "it opened again for the same profession")
        st.ids, st.id = { 1, 2 }, 171
        PT.Update()
        assert(PT.win:IsShown(), "it stayed closed for another profession")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "profession tasks: closing the profession window mid-switch closes the task window", fn = function()
    ProfRig(function(IF, TK, PT, frame, _, st)
        PT.Update()
        assert(PT.win:IsShown(), "the window did not open")
        st.changing = true
        frame:Hide()
        assert(not PT.win:IsShown(), "the profession window's Hide did not close it")
        st.changing = false
        frame:Show()
        assert(PT.win:IsShown(), "it did not open again")
        st.changing = true
        ProfEvent("TRADE_SKILL_CLOSE")
        assert(not PT.win:IsShown(), "TRADE_SKILL_CLOSE did not close it")
        -- (not the player's close: the profession window opening again brings it back)
        st.changing = false
        PT.Update()
        assert(PT.win:IsShown(), "it stayed closed after TRADE_SKILL_CLOSE")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "profession tasks: none for a linked or a guild profession", fn = function()
    ProfRig(function(IF, TK, PT, _, _, st)
        st.linked = true
        PT.Update()
        assert(not PT.win:IsShown(), "opened for a linked profession")
        st.linked, st.guild = false, true
        PT.Update()
        assert(not PT.win:IsShown(), "opened for a guild profession")
        st.guild = false
        PT.Update()
        assert(PT.win:IsShown(), "did not open for a normal one")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "profession tasks: height from the list", fn = function()
    ProfRig(function(IF, TK, PT, _, Task)
        IF.charDB.tasks = { Task(1) }
        PT.Update()
        local h1 = PT.win:GetHeight()
        IF.charDB.tasks = {}
        for i = 1, 9 do IF.charDB.tasks[i] = Task(i % 2 + 1) end
        PT.Update()
        assert(PT.win:GetHeight() - h1 == 6 * 48, "heights " .. h1 .. " / " .. PT.win:GetHeight())
        for _ = 1, 8 do PT.list:Step(1) end
        PT.Render()
        assert(PT.list.top > 1, "the list did not scroll")
    end)
end }

-- (S-310: the loot field, found among the Panel's blocks)
local function LootField()
    local IF = rawget(_G, "ImprovedForever")
    for _, b in ipairs(IF.Panel.Blocks()) do
        if b.def.key == "loot" then return b end
    end
end

CHECKS[#CHECKS + 1] = { name = "panel: the loot field shows the run's worth and gold an hour", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if IF and IF.Panel and not IF.Loot then
        assert(not LootField(), "a loot field without the Loot module")
        return
    end
    LootRig(function(f, IF, Lo)
        if not IF.Panel then return end
        Lo.Restart()
        f.Loot(1)
        local b = LootField()
        assert(b and b.live, "no loot field")
        assert(b.value:find(IF.ItemValue.Money(Lo.Run().value), 1, true), "a loot did not reach the field: " .. tostring(b.value))
        for _ = 1, 6 do Lo.Tick() end
        local run = Lo.Run()
        assert(run.rate, "no rate after a minute")
        assert(b.value:find(IF.ItemValue.Money(run.value), 1, true), "worth missing: " .. tostring(b.value))
        assert(b.value:find(IF.ItemValue.Money(run.rate), 1, true), "rate missing: " .. tostring(b.value))
    end)
end }

CHECKS[#CHECKS + 1] = { name = "panel: a right-click on the loot field restarts the run", fn = function()
    LootRig(function(f, IF, Lo)
        if not IF.Panel then return end
        Lo.Restart()
        f.Loot(1)
        for _ = 1, 6 do Lo.Tick() end
        assert(Lo.Run().value > 0 and Lo.Run().s > 0, "no run to restart")
        local b = LootField()
        local was, toggled = Lo.Toggle, 0
        Lo.Toggle = function() toggled = toggled + 1 end
        local ok, e = pcall(function()
            b.__scripts.OnMouseUp(b, "LeftButton")
            assert(toggled == 1, "a left click did not open the window")
            assert(Lo.Run().value > 0, "a left click changed the run")
            b.__scripts.OnMouseUp(b, "RightButton")
        end)
        Lo.Toggle = was
        assert(ok, e)
        assert(Lo.Run().value == 0 and Lo.Run().s == 0, "the run was not restarted")
        assert(toggled == 1, "a right click opened the window")
        assert(not b.value:find(IF.ItemValue.Money(10), 1, true), "the field kept the old worth: " .. tostring(b.value))
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: a kill, a herb, a fish and a chest land under their origin; rewards, mail and others' don't", fn = function()
    LootRig(function(f, IF, Lo)
        local H = Lo.Handle
        -- a kill
        H("LOOT_OPENED", false); f.Loot(1); H("LOOT_CLOSED")
        -- a herb: the gathering cast just before; the chest's GUID would say "other"
        f.now = 100
        rawset(_G, "GetLootSourceInfo", function() return "GameObject-0-1" end)
        H("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 2366)
        H("LOOT_OPENED", false); f.Loot(2); H("LOOT_CLOSED")
        -- (an autoloot line just after the close, inside the window: still the herb's; one long after: other)
        f.now = 101
        f.Loot(8)
        f.now = 150
        f.Loot(9)
        -- a fish, though a creature's GUID is given
        f.now = 200
        rawset(_G, "IsFishingLoot", function() return true end)
        rawset(_G, "GetLootSourceInfo", function() return "Creature-0-1" end)
        H("LOOT_OPENED", false); f.Loot(3); H("LOOT_CLOSED")
        rawset(_G, "IsFishingLoot", function() return false end)
        -- a chest
        f.now = 300
        rawset(_G, "GetLootSourceInfo", function() return "GameObject-0-1" end)
        H("LOOT_OPENED", false); f.Loot(4); H("LOOT_CLOSED")
        -- (a line long after the window closed: other)
        f.now = 400
        f.Loot(7)
        -- a quest reward or purchase, and another's loot: not counted
        H("CHAT_MSG_LOOT", "You receive item: " .. f.Link(5))
        H("CHAT_MSG_LOOT", "Bob receives loot: " .. f.Link(5))
        -- a letter's item, mail open
        rawset(_G, "MailFrame", { IsShown = function() return true end })
        f.Loot(6)
        local function Ids(origin)
            local out = {}
            for _, it in ipairs(Lo.Items(7, origin, false, "Westfall", "Sentinel Hill")) do out[#out + 1] = it.id end
            table.sort(out)
            return table.concat(out, ",")
        end
        assert(Ids("m") == "1", "enemies: " .. Ids("m"))
        assert(Ids("g") == "2,8", "gathering: " .. Ids("g"))
        assert(Ids("f") == "3", "fishing: " .. Ids("f"))
        assert(Ids("o") == "4,7,9", "other: " .. Ids("o"))
        assert(Ids("all") == "1,2,3,4,7,8,9", "all: " .. Ids("all"))
        -- a corpse targeted, the source GUID nil or secret: still an enemy's
        f.now = 500
        rawset(_G, "MailFrame", { IsShown = function() return false end })
        rawset(_G, "UnitExists", function() return true end)
        rawset(_G, "UnitIsDead", function() return true end)
        rawset(_G, "UnitIsPlayer", function() return false end)
        rawset(_G, "GetLootSourceInfo", function() return nil end)
        H("LOOT_OPENED", false); f.Loot(10); H("LOOT_CLOSED")
        assert(Ids("m") == "1,10", "nil GUID, dead target: " .. Ids("m"))
        f.now = 600
        rawset(_G, "GetLootSourceInfo", function() return "Creature-0-1" end)
        rawset(_G, "issecretvalue", function(v) return v == "Creature-0-1" end)
        H("LOOT_OPENED", false); f.Loot(11); H("LOOT_CLOSED")
        rawset(_G, "issecretvalue", nil)
        assert(Ids("m") == "1,10,11", "secret GUID, dead target: " .. Ids("m"))
    end)
end }

CHECKS[#CHECKS + 1] = { name = "week: seven days from Monday, local midnights, the new year and the clock changes included", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Diary) then return end
    for w = 0, 52 do
        local t = time({ year = 2026, month = 1, day = 5 + 7 * w, hour = 12 })
        local week = IF.Week.Numbers(t, false, t)
        assert(#week.days == 7, "days of week " .. w)
        for i, day in ipairs(week.days) do
            local d = date("*t", day.t)
            assert(d.hour == 0 and d.wday == (i % 7) + 1, "day " .. i .. " of week " .. w)
        end
    end
    local ny = IF.Week.Numbers(time({ year = 2027, month = 1, day = 1, hour = 12 }), false, time())
    assert(date("%Y-%m-%d", ny.days[1].t) == "2026-12-28" and date("%Y-%m-%d", ny.days[7].t) == "2027-01-03", "the new year's week")
end }

CHECKS[#CHECKS + 1] = { name = "week: an empty day is nil, no loot module leaves the other numbers, a source short of the week before has no comparison", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Diary) then return end
    local wasDiary, wasDamage, wasLedger, wasLoot, wasModule = IF.charDB.diary, IF.charDB.damage, IF.db.ledger, IF.db.loot, IF.Loot
    IF.charDB.diary, IF.charDB.damage, IF.db.ledger, IF.db.loot = nil, nil, nil, nil
    local ok, e = pcall(function()
        local now = time({ year = 2026, month = 6, day = 10, hour = 12 })
        local week = IF.Week.Numbers(now, false, now)
        for _, day in ipairs(week.days) do
            assert(day.earned == nil and day.loot == nil and day.damage == nil and day.quests == nil, "an empty day is nil")
        end
        -- (damage keeps 30 days: the week of June 1st, seen from July 20th, has no comparison)
        local far = IF.Week.Numbers(now, false, time({ year = 2026, month = 7, day = 20, hour = 12 }))
        assert(far.prev.damage == nil and far.prev.fights == nil, "damage keeps 30 days")
        if IF.Finances then assert(far.prev.earned == nil and far.prev.net == nil, "no booking before the week before: no comparison") end
        IF.Loot = nil
        local noLoot = IF.Week.Numbers(now, false, now)
        assert(noLoot.loot == nil and noLoot.item == nil and noLoot.days[1].loot == nil, "no loot without the module")
        if IF.Damage then assert(noLoot.fights ~= nil, "the damage stays without the loot module") end
    end)
    IF.Loot = wasModule
    IF.charDB.diary, IF.charDB.damage, IF.db.ledger, IF.db.loot = wasDiary, wasDamage, wasLedger, wasLoot
    if IF.Damage then IF.Damage.Fights() end
    assert(ok, e)
end }

CHECKS[#CHECKS + 1] = { name = "week: the level a week starts at is the last level before it, the week's end the last level of the week", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Diary) then return end
    local wasDiary = IF.charDB.diary
    IF.charDB.diary = { v = 1, d = { ["2026-06-05"] = { "720;level;21" }, ["2026-06-09"] = { "600;level;23" } } }
    local ok, e = pcall(function()
        local now = time({ year = 2026, month = 6, day = 10, hour = 12 })
        local week = IF.Week.Numbers(now, false, now)
        assert(week.levelFrom == 21 and week.levelTo == 23, "levels " .. tostring(week.levelFrom) .. " " .. tostring(week.levelTo))
    end)
    IF.charDB.diary = wasDiary
    assert(ok, e)
end }

CHECKS[#CHECKS + 1] = { name = "loot: time in a rest area doesn't count; gold per hour of a place is its worth over its time", fn = function()
    LootRig(function(f, IF, Lo)
        f.items[1] = { sell = 100, q = 1, bind = 0 }
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        for _ = 1, 6 do Lo.Tick() end
        rawset(_G, "IsResting", function() return true end)
        for _ = 1, 6 do Lo.Tick() end
        local d = Lo.Data(7, "all", false)
        local p = d.places[1]
        assert(p.s == 60 and Lo.Run().s == 60, "seconds: " .. p.s)
        assert(p.value == 100 and p.rate == math.floor(100 * 3600 / 60) and d.rate == p.rate, "rate: " .. tostring(p.rate))
        assert(Lo.PerHour(100, 59) == nil, "under a minute has no rate")
        -- (the places in order of their rate, one without a rate last)
        f.zone = "Elwynn"
        f.items[2] = { sell = 5, q = 1, bind = 0 }
        Lo.Handle("LOOT_OPENED", false); f.Loot(2); Lo.Handle("LOOT_CLOSED")
        rawset(_G, "IsResting", function() return false end)
        for _ = 1, 6 do Lo.Tick() end
        d = Lo.Data(7, "all", false)
        assert(d.places[1].zone == "Westfall" and d.places[2].zone == "Elwynn", "order of places")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: the auction price after the cut counts when higher, the vendor's pay as rough without; a past day stays", fn = function()
    LootRig(function(f, IF, Lo)
        local price
        IF.ItemValue.UseAuction({ price = function(id) return price end, counts = function() return false end,
            share = function() return 0 end, minGain = function() return 0 end })
        local function Value(now)
            local items = Lo.Items(7, "all", false, "Westfall", "Sentinel Hill", now)
            return items[1] and items[1].value, items[1] and items[1].rough
        end
        price = 50.7
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        local v, rough = Value()
        assert(v == 50 and rough == false, "auction price: " .. tostring(v))
        -- (settled today: a new price doesn't move it)
        price = 99
        assert(Value() == 50, "kept once settled")
        -- (an auction price lower than the vendor's: the vendor's)
        f.items[2] = { sell = 80, q = 1, bind = 0 }
        price = 20
        Lo.Handle("LOOT_OPENED", false); f.Loot(2); Lo.Handle("LOOT_CLOSED")
        local ids = Lo.Items(7, "all", false, "Westfall", "Sentinel Hill")
        local two
        for _, it in ipairs(ids) do if it.id == 2 then two = it end end
        assert(two.value == 80 and two.rough == false, "vendor's pay when higher")
        -- (no auction price: the vendor's, rough, until the day is over)
        price = nil
        f.items[3] = { sell = 10, q = 1, bind = 0 }
        Lo.Handle("LOOT_OPENED", false); f.Loot(3); Lo.Handle("LOOT_CLOSED")
        local three
        for _, it in ipairs(Lo.Items(7, "all", false, "Westfall", "Sentinel Hill")) do if it.id == 3 then three = it end end
        assert(three.value == 10 and three.rough == true, "vendor's pay, rough")
        -- (the day moves one real day back: over, so its rough value is kept)
        local realm = IF.db.loot.r[GetRealmName()]
        realm[f.Day(1)], realm[f.Day(0)] = realm[f.Day(0)], nil
        local function Three()
            for _, it in ipairs(Lo.Items(7, "all", false, "Westfall", "Sentinel Hill")) do
                if it.id == 3 then return it end
            end
        end
        assert(Three().value == 10 and Three().rough == true, "day over: kept")
        price = 80
        assert(Three().value == 10 and Three().rough == true, "a past day stays: " .. Three().value)
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: a reload keeps the run, a new day at login starts it again, Restart clears it", fn = function()
    LootRig(function(f, IF, Lo)
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        Lo.Tick()
        local run = IF.charDB.loot.run
        run.day = "2000-01-01"
        Lo.Handle("PLAYER_ENTERING_WORLD", false, true)
        assert(IF.charDB.loot.run == run and run.s == 10, "a reload keeps the run")
        Lo.Handle("PLAYER_ENTERING_WORLD", true, false)
        assert(IF.charDB.loot.run ~= run and IF.charDB.loot.run.day == f.Day(0) and IF.charDB.loot.run.s == 0, "a new day")
        run = IF.charDB.loot.run
        Lo.Handle("PLAYER_ENTERING_WORLD", true, false)
        assert(IF.charDB.loot.run == run, "a second login the same day keeps it")
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        Lo.Tick()
        Lo.Restart()
        run = Lo.Run()
        assert(run.s == 0 and run.value == 0 and run.coin == 0, "Restart: " .. run.value)
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: days older than 90 are deleted, the 90th stays", fn = function()
    LootRig(function(f, IF, Lo)
        local day = function() return { u = {}, c = {} } end
        IF.db.loot = { v = 1, r = { Realm = { [f.Day(89)] = day(), [f.Day(90)] = day(), [f.Day(91)] = day() },
            Other = { [f.Day(120)] = day() } } }
        Lo.Prune()
        local r = IF.db.loot.r
        assert(r.Realm[f.Day(89)] and r.Realm[f.Day(90)], "89 and 90 days stay")
        assert(not r.Realm[f.Day(91)] and not r.Other[f.Day(120)], "older are gone")
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: all characters sum those of this realm only", fn = function()
    LootRig(function(f, IF, Lo)
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        local today = f.Day(0)
        local other = function() return { Westfall = { ["Sentinel Hill"] = { s = 60, c = 5, m = { [1] = 2 } } } } end
        IF.db.loot.r.Realm[today].c.Bob = other()
        IF.db.loot.r.Elsewhere = { [today] = { u = {}, c = { Carl = other() } } }
        -- (Player: 10; Bob: 2 x 10 and 5 copper)
        assert(Lo.Data(7, "all", false).value == 10, "this character")
        local d = Lo.Data(7, "all", true)
        assert(d.value == 10 + 20 + 5 and d.coin == 5 and d.s == 60, "this realm: " .. d.value)
    end)
end }

-- (S-374: loot is kept by the full name; the first name's day is renamed at login, namesakes keep their own)
CHECKS[#CHECKS + 1] = { name = "loot: namesakes keep their own loot, the first name's day moves to the full name", fn = function()
    LootRig(function(f, IF, Lo)
        local wasName, wasFull = UnitName, GetUnitName
        local ok, e = pcall(function()
            UnitName = function() return "Olaaf" end
            GetUnitName = function() return "Olaaf Faalo" end
            IF.db.loot = { v = 1, r = { [GetRealmName()] = { [f.Day(0)] = { u = {}, c = { Olaaf = { Westfall = { [""] = { s = 60, c = 0, m = { [1] = 2 } } } } } } } } }
            Lo.Rename()
            local day = IF.db.loot.r[GetRealmName()][f.Day(0)]
            assert(day.c["Olaaf Faalo"] and day.c.Olaaf == nil, "the first name's day is renamed")
            assert(Lo.Data(7, "all", false).value == 20, "the full name has the loot")
            GetUnitName = function() return "Olaaf Smith" end
            assert(Lo.Data(7, "all", false).value == 0, "a namesake has none of it")
        end)
        UnitName, GetUnitName = wasName, wasFull
        if not ok then error(e, 0) end
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot: coins booked in the ledger count, other sources don't", fn = function()
    LootRig(function(f, IF, Lo)
        IF.Ledger.Book("coin", 120, 1)
        IF.Ledger.Book("quest", 500)
        IF.Ledger.Book("coin", -30, 1)
        local d = Lo.Data(7, "all", false)
        assert(d.coin == 120 and d.value == 120 and Lo.Run().coin == 120, "coins: " .. d.coin)
        assert(Lo.Data(7, "m", false).value == 0, "not in an origin's worth")
    end)
end }

-- (S-309: the Loot window reads what Lo.Data / Lo.Items read)
local function LootWindowRig(body)
    LootRig(function(f, IF, Lo)
        if not Lo.Window then return end
        local V = Lo.Window
        local M = function(c, rough)
            return c == 0 and "|cff9d917a-|r" or ((rough and "~" or "") .. IF.ItemValue.Money(c))
        end
        local function Place(zone, items, s, c)
            local day = IF.db.loot.r[GetRealmName()][f.Day(0)] or { u = {}, c = {} }
            IF.db.loot.r[GetRealmName()][f.Day(0)] = day
            local me = UnitName("player")
            day.c[me] = day.c[me] or {}
            day.c[me][zone] = { [""] = { s = s or 60, c = c or 0, m = items } }
        end
        IF.db.loot = { v = 1, r = { [GetRealmName()] = {} } }
        local ok, e = pcall(body, f, IF, Lo, V, M, Place)
        if V.Press then V.detail, V.sel, V.top = nil, 1, 1 end
        if not ok then error(e, 0) end
    end)
end

CHECKS[#CHECKS + 1] = { name = "loot window: sums equal the reading per origin and period", fn = function()
    LootWindowRig(function(f, IF, Lo, V, M)
        f.items[1], f.items[2], f.items[3] = { sell = 100, q = 1, bind = 0 }, { sell = 30, q = 1, bind = 0 }, { sell = 7, q = 1, bind = 0 }
        Lo.Handle("LOOT_OPENED", false); f.Loot(1); Lo.Handle("LOOT_CLOSED")
        f.now = 100
        rawset(_G, "GetLootSourceInfo", function() return "GameObject-0-1" end)
        Lo.Handle("UNIT_SPELLCAST_SUCCEEDED", "player", nil, 2366)
        Lo.Handle("LOOT_OPENED", false); f.Loot(2); Lo.Handle("LOOT_CLOSED")
        f.now = 500
        f.Loot(3)
        IF.Ledger.Book("coin", 25, 1)
        for _ = 1, 8 do Lo.Tick() end
        local me, realm = UnitName("player"), GetRealmName()
        IF.db.loot.r[realm][f.Day(10)] = { u = {}, c = { [me] = { Duskwood = { [""] = { s = 600, c = 4, m = { [1] = 3 } } } } } }
        local origins, periods = { "all", "m", "g", "f", "o" }, { 7, 30, 90 }
        for oi, origin in ipairs(origins) do
            for pi, period in ipairs(periods) do
                for _, all in ipairs({ false, true }) do
                    V.origin, V.period, V.all, V.detail = oi, pi, all, nil
                    Lo.Open()
                    local d = Lo.Data(period, origin, all)
                    local tag = ("%s/%d/%s"):format(origin, period, tostring(all))
                    local want = { M(d.value, d.rough), M(d.vendor), M(d.coin), Lo.Duration(d.s), M(d.rate, d.rough) }
                    for i, p in ipairs(V.sums) do
                        assert(p.value:GetText() == want[i], ("sum %d %s: %s, want %s"):format(i, tag, tostring(p.value:GetText()), want[i]))
                    end
                    local run = Lo.Run()
                    assert(V.runText:GetText():find(M(run.value, run.rough), 1, true) and run.value > 0, "run bar " .. tag)
                    for i, day in ipairs(d.days) do
                        local sum = 0
                        for _, v in ipairs(V.parts[i]) do sum = sum + v end
                        local own = origin == "all" and day.m + day.g + day.f + day.o + day.coin or day[origin]
                        assert(sum == own, ("bars of day %d %s: %d, want %d"):format(i, tag, sum, own))
                    end
                end
            end
        end
        -- (the ten-day-old day is in 30 days, not in 7; Duskwood's coins and time show)
        assert(Lo.Data(30, "all", false).s - Lo.Data(7, "all", false).s == 600, "an older day")
        Lo.Toggle()
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot window: the longest list of places scrolls inside the frame", fn = function()
    LootWindowRig(function(f, IF, Lo, V, M, Place)
        for i = 1, 14 do Place("Zone" .. string.char(64 + i), { [i] = 1 }) end
        V.origin, V.period, V.all, V.sel, V.top, V.detail = 1, 1, false, 1, 1, nil
        Lo.Open()
        local layout = Lo.Layout
        local count = #Lo.Data(7, "all", false).places
        assert(count == 14 and count > layout.rows, "places: " .. count)
        local function Walk(label, n)
            local reached = {}
            for _ = 1, n do
                V:Render()
                local shown = 0
                for i, r in ipairs(V.rows) do
                    if r:IsShown() then
                        shown = shown + 1
                        local _, _, _, _, y = r:GetPoint(1)
                        assert(-y == layout.rowTop(i) and -y + r:GetHeight() <= V.list:GetHeight(),
                            ("%s row %d reaches %s of %s"):format(label, i, -y + r:GetHeight(), V.list:GetHeight()))
                        if r.index == V.sel then reached[V.sel] = true end
                    end
                end
                assert(shown == layout.rows, label .. " rows shown: " .. shown)
                V.Press("DOWN", true)
            end
            for i = 1, n do assert(reached[i], label .. " row " .. i .. " not reached") end
        end
        Walk("places", count)
        -- (a place with more items than rows)
        local many = {}
        for i = 1, 12 do many[i] = 1 end
        Place("Zoneitems", many)
        V.sel, V.top, V.detail = 1, 1, { zone = "Zoneitems", sub = "" }
        Walk("items", 12)
        Lo.Toggle()
    end)
end }

CHECKS[#CHECKS + 1] = { name = "loot window: A lists a place's items by worth, B goes back; X, Y, Right switch", fn = function()
    LootWindowRig(function(f, IF, Lo, V, M, Place)
        f.items[1], f.items[2], f.items[3] = { sell = 100, q = 1, bind = 0 }, { sell = 0, q = 1, bind = 0 }, { sell = 30, q = 1, bind = 0 }
        Place("Westfall", { [1] = 1, [2] = 1, [3] = 1 })
        Place("Elwynn", { [3] = 1 }, 3600)
        V.origin, V.period, V.all, V.sel, V.top, V.detail = 1, 1, false, 1, 1, nil
        Lo.Open()
        local places = Lo.Data(7, "all", false).places
        V.Press("DOWN", true)
        local want = places[2]
        V.Press("A", true)
        assert(V.detail and V.detail.zone == want.zone, "A opened " .. tostring(V.detail and V.detail.zone))
        local items = Lo.Items(7, "all", false, want.zone, "")
        for i, it in ipairs(items) do assert(V.rows[i].entry.id == it.id, "item row " .. i) end
        V.Press("B", true)
        assert(V.detail, "B closes on its release only")
        V.Press("B", false)
        assert(not V.detail and V.sel == 2, "B went back to the place")
        V.sel = 1
        for _, p in ipairs(Lo.Data(7, "all", false).places) do if p.zone == "Westfall" then V.sel = _ end end
        V.Press("A", true)
        local ids = {}
        for i = 1, 3 do ids[i] = V.rows[i].entry.id end
        assert(table.concat(ids, ",") == "1,3,2" and V.rows[3].entry.value == 0, "by worth, the empty last: " .. table.concat(ids, ","))
        V.Press("B", false)
        -- (X, Y, Right)
        V.Press("X", true)
        assert(V.all == true, "X: all characters")
        V.Press("Y", true)
        assert(V.origin == 2, "Y: next source")
        for _ = 1, 5 do V.Press("Y", true) end
        assert(V.origin == 2, "Y wraps round five")
        V.Press("RIGHT", true)
        assert(V.period == 2, "Right: 30 days")
        V.Press("RIGHT", true) V.Press("RIGHT", true)
        assert(V.period == 3, "Right stops at 90 days")
        V.Press("LEFT", true)
        assert(V.period == 2, "Left: back")
        -- (L3 opens the menu; its choice restarts the run)
        Lo.Restart()
        IF.charDB.loot.run.c, IF.charDB.loot.run.s = 9, 60
        V.Press("LS", true)
        assert(Lo.Run().value == 9, "the run counts before")
        V.Press("A", true)
        assert(Lo.Run().s == 0 and Lo.Run().value == 0, "Restart run: " .. Lo.Run().value)
        -- a restart from outside the window (the Panel field) re-renders it
        IF.charDB.loot.run.c, IF.charDB.loot.run.s = 9, 60
        V:Render()
        local before = V.runText:GetText()
        Lo.Restart()
        assert(V.runText:GetText() ~= before, "window re-renders on Restart")
        Lo.Toggle()
    end)
end }

-- (S-315: Forever's own rectangles; Marshal Dughan's spot worked out by hand in plans/outcomes/S-314.md)
CHECKS[#CHECKS + 1] = { name = "flight map: a finished quest's ? at its NPC, in the tooltips too", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if BARE or not (IF and IF.PeekMap) then return end
    local GD = IF.GameData
    -- (north, west, south, east of each map in yards)
    local rects = { [1429] = { -7939.58, 1535.42, -10254.17, -1935.42 }, [1415] = { 7466.6, 16000, -16000, -19199.9 } }
    local function Vec(x, y) return { x = x, y = y } end
    local want = { C_Map = {
        GetWorldPosFromMapPos = function(map, p)
            local r = rects[map]
            if r then return 0, Vec(r[1] - p.y * (r[1] - r[3]), r[2] - p.x * (r[2] - r[4])) end
        end,
        GetMapPosFromWorldPos = function(_, p, map)
            local r = rects[map]
            if r then return map, Vec((r[2] - p.y) / (r[2] - r[4]), (r[1] - p.x) / (r[1] - r[3])) end
        end,
        GetMapWorldSize = function(map) local r = rects[map] return r[2] - r[4], r[1] - r[3] end,
    }, CreateVector2D = Vec, GetTaxiMapID = function() return 1415 end, NumTaxiNodes = function() return 2 end,
        TaxiNodeGetType = function() return "REACHABLE" end }
    -- (a flight point beside him, one far off)
    local nodes = { { 0.4524, 0.7215 }, { 0.6, 0.3 } }
    want.TaxiNodePosition = function(i) return unpack(nodes[i]) end
    local quests = { { questID = 1, title = "Done" }, { questID = 2, title = "Also done" }, { questID = 3, title = "Open" } }
    want.C_QuestLog = setmetatable({ GetNumQuestLogEntries = function() return #quests end,
        GetInfo = function(i) return quests[i] end, IsComplete = function(id) return id == 1 end,
        ReadyForTurnIn = function(id) return id == 2 end }, { __index = C_QuestLog })
    local lines = {}
    want.GameTooltip = setmetatable({ AddLine = function(_, t) lines[#lines + 1] = t end,
        AddDoubleLine = function(_, a, b) lines[#lines + 1] = a .. "=" .. b end }, { __index = GameTooltip })
    local was, finisher = {}, GD.QuestFinisherNpc
    for k, v in pairs(want) do was[k] = rawget(_G, k) rawset(_G, k, v) end
    local buttons = {}
    local create = CreateFrame
    CreateFrame = function(kind, name, parent, ...)
        local f = create(kind, name, parent, ...)
        if parent == TaxiRouteMap then buttons[#buttons + 1] = f end
        return f
    end
    local ok, e = pcall(function()
        local inset = Frame()
        inset:SetSize(580, 580)
        TaxiFrame.InsetBg = inset
        for i = 1, 2 do
            _G["TaxiButton" .. i] = Frame()
            _G["TaxiButton" .. i].GetID = function() return i end
            _G["TaxiButton" .. i]:SetPoint("CENTER", inset, "BOTTOMLEFT", i == 1 and 400 or 348, 406)
        end
        GD.QuestFinisherNpc = function() return 240 end
        TaxiFrame:Show()
        TaxiFrame:GetScript("OnShow")(TaxiFrame)
        local shown = {}
        for _, b in ipairs(buttons) do if b:IsShown() then shown[#shown + 1] = b end end
        assert(#shown == 1, "one ? for two quests at one NPC: " .. #shown)
        local _, _, _, x, y = shown[1]:GetPoint(1)
        assert(math.abs(x - 262) < 1 and math.abs(y - 162) < 1, ("Dughan at %s, %s"):format(x, y))
        shown[1]:GetScript("OnEnter")(shown[1])
        assert(table.concat(lines, ";") == "Ready to hand in;Done=Marshal Dughan;Also done=Marshal Dughan",
            table.concat(lines, ";"))
        lines = {}
        TaxiNodeOnButtonEnter(TaxiButton1)
        assert(lines[1] == "2 quests to hand in nearby" and #lines == 3, "near: " .. table.concat(lines, ";"))
        lines = {}
        TaxiNodeOnButtonEnter(TaxiButton2)
        assert(#lines == 0, "a far flight point: " .. table.concat(lines, ";"))
        -- (a flight point on the very spot: the ? beside it, not over it)
        TaxiButton1:SetPoint("CENTER", inset, "BOTTOMLEFT", 262, 162)
        TaxiFrame:GetScript("OnShow")(TaxiFrame)
        _, _, _, x, y = shown[1]:GetPoint(1)
        local off = math.max(math.abs(x - 262), math.abs(y - 162))
        assert(off >= 17 and off < 22, "beside the flight point: " .. off)
        -- (another continent's map: none)
        want.C_Map.GetMapPosFromWorldPos = function() end
        TaxiFrame:GetScript("OnShow")(TaxiFrame)
        assert(not shown[1]:IsShown(), "a ? of another continent")
    end)
    CreateFrame = create
    GD.QuestFinisherNpc = finisher
    for k in pairs(want) do rawset(_G, k, was[k]) end
    if not ok then error(e, 0) end
end }

-- In an instance the game keeps what its frames say of themselves from addons: ours opens and is placed all the same
CHECKS[#CHECKS + 1] = { name = "wiki: a page opens with the game's frames secret, and one that can't be drawn says so", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Wiki) then return end
    local SECRET = setmetatable({}, { __lt = function() error("compared a secret") end, __le = function() error("compared a secret") end,
        __add = function() error("counted with a secret") end, __mul = function() error("counted with a secret") end })
    local function Hidden() return SECRET end
    local child = CreateFrame("Frame")
    child.GetName, child.IsShown = Hidden, Hidden
    local bags = CreateFrame("Frame")
    for _, k in ipairs({ "GetAlpha", "GetCenter", "GetLeft", "GetRight", "GetTop", "GetBottom", "GetHeight" }) do bags[k] = Hidden end
    bags.GetChildren = function() return child end
    bags.FrameGlow = bags
    local keep = {}
    local want = { issecretvalue = function(v) return v == SECRET end, SmartNavigation = { Pointer = bags },
        GamepadMode = { FrameControlsManager = { focusedFrame = bags, shownFrames = { bags } } },
        ContainerFrameCombinedBags = bags, LootFrame = bags, GetUIPanel = function() return bags end, GetUIPanelWidth = Hidden, NUM_CONTAINER_FRAMES = 0 }
    for k, v in pairs(want) do keep[k] = rawget(_G, k) rawset(_G, k, v) end
    local pad, note = IF.Input.Pad, IF.NoteError
    IF.Input.Pad = function() return true end
    local book = IF.Wiki.book
    local ok, e = pcall(function()
        IF.Wiki.Open(2589, "bags")
        assert(book:IsShown() and #book.stack == 1, "the page isn't open")
        IF.Focus.Place(book.window or book.panel)
        local noted
        IF.NoteError = function(_, err) noted = err end
        book.stack[1].heading = function() error("no heading") end
        book:Render()
        assert(tostring(noted):find("no heading", 1, true), "an error in a page isn't logged")
    end)
    IF.Input.Pad, IF.NoteError = pad, note
    book:Close()
    for k in pairs(want) do rawset(_G, k, keep[k]) end
    if not ok then error(e, 0) end
end }

-- (Wailing Caverns: a hidden target and the rares both open the page of all that lives there)
CHECKS[#CHECKS + 1] = { name = "wiki: a dungeon's page", fn = function()
    local IF = rawget(_G, "ImprovedForever")
    if not (IF and IF.Wiki) or BARE then return end
    local want = { IsInInstance = function() return true, "party" end, UnitGUID = function() return "hidden" end,
        GetInstanceInfo = function() return "Die Höhlen des Wehklagens", "party", 1, "", 5, 0, false, 43 end,
        issecretvalue = function(v) return v == "hidden" end }
    local keep = {}
    for k, v in pairs(want) do keep[k] = rawget(_G, k) rawset(_G, k, v) end
    local book = IF.Wiki.book
    local ok, e = pcall(function()
        for _, open in ipairs({ "OpenTarget", "OpenRares" }) do
            IF.Wiki[open]()
            local p = book.stack[1]
            assert(book:IsShown() and p:heading().title == "Die Höhlen des Wehklagens", open .. ": not the dungeon's page")
            local mutanus
            for i, l in ipairs(p.lines) do
                if l.id == 3654 then mutanus = i end
            end
            assert(#p.lines == 3 and mutanus == 3, open .. ": Mutanus not the strongest of " .. #p.lines)
            book:Close()
        end
    end)
    for k in pairs(want) do rawset(_G, k, keep[k]) end
    if not ok then error(e, 0) end
end }

local args = { ... }
if BARE then table.remove(args, 1) end
if args[1] == "each" then
    -- Each module alone with the core, in a fresh state each time
    local all = allFolders()
    local script = arg and arg[0] or "tools/loadcheck.lua"
    local total = 0
    for _, folder in ipairs(all) do
        if folder ~= "ImprovedForever" then
            print("== ImprovedForever + " .. folder)
            local ok = os.execute("luajit " .. script .. " ImprovedForever " .. folder)
            if ok ~= 0 and ok ~= true then total = total + 1 end
        end
    end
    print("== all")
    local ok = os.execute("luajit " .. script .. " all")
    if ok ~= 0 and ok ~= true then total = total + 1 end
    print("== all, without QuestieDB")
    ok = os.execute("luajit " .. script .. " bare all")
    if ok ~= 0 and ok ~= true then total = total + 1 end
    os.exit(total == 0 and 0 or 1)
end
local folders = args[1] == "all" and allFolders() or args
run(folders, CHECKS)
print(failures == 0 and "  ok" or ("  " .. failures .. " error(s)"))
os.exit(failures == 0 and 0 or 1)
