-- Square (X on Xbox, PAD3) is the game's Interact: on an enemy it swings
-- the melee weapon. With a wand in the ranged slot it shoots instead; on
-- anything else it stays the game's own press (a click on its button, so
-- talking, looting... go on as before). Override.lua binds the macro below
-- on PAD3 like any override of the Bindings tab. Off until the player turns it
-- on (General tab, or /if wandshoot; IF.db.wandShoot = true): on by default it
-- took Square from players who never asked for it.
local _, IF = ...

local W = {}
IF.WandShoot = W

local RANGED_SLOT = 18

local function Wielding()
    local id = GetInventoryItemID("player", RANGED_SLOT)
    if not id then return false end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(id)
    local wand = Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Wand or 19
    return class == (Enum and Enum.ItemClass and Enum.ItemClass.Weapon or 2) and subclass == wand
end

-- The wand's Shoot, by ID: the client names it in its own language
local SHOOT = 5019

-- Its name while learned, as the macro needs
local function ShootName()
    local known = IsPlayerSpell or IsSpellKnown
    if not (known and known(SHOOT)) then return nil end
    local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(SHOOT)
    return info and info.name
end

-- The game's crossbar button under Square (the left face button, the first
-- of its face group) for a layer of its bars: top (no trigger), left (L2),
-- right (R2), bottom (both). The top one is the game's own Interact.
local BARS = { [""] = "topBar", LT = "leftBar", RT = "rightBar", LTRT = "bottomBar" }

local function GameButton(layer)
    local main = _G.GamepadMainActionBarFrame
    local bars = main and main.PageUnit and main.PageUnit.actionBars
    local bar = bars and bars[BARS[layer]]
    local group = bar and bar.Right
    return group and group.ActionButton1
end

local function MacroBody(slot, id, subtype)
    local title = GetActionText(slot)
    if id and subtype ~= "spell" and subtype ~= "item" then
        local name, _, body = GetMacroInfo(id)
        if body and (not title or title == name) then return body end
    end
    -- Slots with a spell/item tooltip can return its ID instead of the macro index.
    if not title or title == "" then return nil end
    local account, character = GetNumMacros()
    local base = MAX_ACCOUNT_MACROS or 120
    local found
    for i = 1, account + character do
        local index = i <= account and i or base + i - account
        local name, _, body = GetMacroInfo(index)
        if name == title and body and body ~= "" then
            if found and found ~= body then return nil end
            found = body
        end
    end
    return found
end

-- Slot and macro events come once per slot, in bursts: only when a setting
-- here reads them, and one Apply for all of a frame's. A crossbar page change
-- re-targets the buttons the layers copy from, so it comes here too
local gathering
local function Regather()
    if not IF.db or gathering then return end
    if not (IF.db.wandShoot == true or IF.db.squareAttack == true) then return end
    gathering = true
    C_Timer.After(0, function()
        gathering = nil
        IF.Override.Apply()
    end)
end

local pageHooked
local function HookPages()
    local main = _G.GamepadMainActionBarFrame
    local unit = main and main.PageUnit
    if pageHooked or not (unit and unit.SetCurrentPage) then return end
    pageHooked = true
    hooksecurefunc(unit, "SetCurrentPage", Regather)
end

local function LayerMacro(layer)
    HookPages()
    local button = GameButton(layer)
    if not button then return nil end
    local slot = tonumber(button.action or button:GetAttribute("action"))
    if slot and slot > 0 then
        local kind, id, subtype = GetActionInfo(slot)
        if kind == "macro" then
            -- /click from a macro cannot launch another macro.
            local body = MacroBody(slot, id, subtype)
            if body and body ~= "" then return body end
        end
    end
    local name = button:GetName()
    return name and ("/click " .. name .. " LeftButton true") or nil
end

-- The macros Square runs, or nil: off, no wand, Shoot not learned or the
-- game's bars not up. The first: "!" keeps a second press from switching
-- Shoot off. The second: what each layer with L2 / R2 held runs, the game's
-- action of that bar (R2 is no modifier, the key comes the same).
function W.Macro()
    if not GameButton("") then return nil end
    local line
    local name = ShootName()
    if IF.db.wandShoot == true and Wielding() and name then
        line = "/cast [@target,harm,nodead] !" .. name
    elseif IF.db.squareAttack == true then
        -- /startattack only starts the swing: a second press never stops it
        line = "/startattack [@target,harm,nodead]"
    else
        return nil
    end
    local layers = {}
    for _, layer in ipairs({ "LT", "RT", "LTRT" }) do layers[layer] = LayerMacro(layer) end
    return line, layers
end

-- Shoot's icon and name while Square would shoot (on, a wand wielded, Shoot
-- learned), else nil: Immersion draws it on Square's tile
function W.Spell()
    if IF.db.wandShoot ~= true or not Wielding() then return nil end
    local name = ShootName()
    local texture = name and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(name)
    if not texture then return nil end
    return texture, name
end

-- Square is ours only while an enemy that lives is targeted: anything else
-- (loot, an NPC, an object) is the game's own press, untouched (a click of
-- ours on its button never auto looted). A state driver flips the binding
-- in secure code, so it follows the target in combat too.
local driver = CreateFrame("Frame", "ImprovedForeverWandDriver", UIParent, "SecureHandlerStateTemplate")
driver:SetAttribute("ic-eval", [[
    self:ClearBindings()
    if self:GetAttribute("ic-on") and self:GetAttribute("state-wand") == "shoot" then
        self:SetBindingClick(true, self:GetAttribute("ic-key"), self:GetAttribute("ic-button"), "LeftButton")
    end
]])
driver:SetAttribute("_onstate-wand", [[ self:RunAttribute("ic-eval") ]])
-- A druid's form, a warrior's stance and a rogue's stealth have their own bar
-- page: the game's own RT / LT + Square binding follows it, the button we click
-- stays on the base page (Maul on the bear bar's RT + Square never ran). So
-- there Square is the game's own press.
local _, class = UnitClass("player")
local PAGED = { DRUID = ",noform", WARRIOR = ",noform", ROGUE = ",nostealth" }
-- (IF.db.wandCombat: only while in combat, so looting after a fight never pulls a mob)
local registered
local function Register()
    local db = IF.db or {}
    local combat = db.wandShoot == true and db.wandCombat == true and "combat," or ""
    local condition = "[" .. combat .. "@target,harm,nodead" .. (PAGED[class] or "") .. "] shoot; none"
    if registered == condition then return end
    registered = condition
    RegisterStateDriver(driver, "wand", condition)
end
Register()

-- Square's key and the secure button it runs while shooting; nil: off.
-- Out of combat only (Override.Apply)
function W.Bind(key, button)
    Register()
    driver:SetAttribute("ic-key", key)
    driver:SetAttribute("ic-button", button)
    driver:SetAttribute("ic-on", key and true or nil)
    if not key then ClearOverrideBindings(driver) end
    SecureHandlerExecute(driver, [[ self:RunAttribute("ic-eval") ]])
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
frame:RegisterEvent("SPELLS_CHANGED")
frame:RegisterEvent("UPDATE_MACROS")
frame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
frame:SetScript("OnEvent", function(_, event)
    if not IF.db then return end
    if event ~= "ACTIONBAR_SLOT_CHANGED" and event ~= "UPDATE_MACROS" then return IF.Override.Apply() end
    Regather()
end)

IF.AddCommand("wandshoot", function()
    IF.db.wandShoot = IF.db.wandShoot ~= true
    IF.Override.Apply()
    IF.Print("{X} shoots the wand: " .. (IF.db.wandShoot == true and "on" or "off"))
end, ": {X} shoots your wand instead of a melee swing")

IF.AddCommand("squareattack", function()
    IF.db.squareAttack = IF.db.squareAttack ~= true
    IF.Override.Apply()
    IF.Print("{X} always attacks: " .. (IF.db.squareAttack == true and "on" or "off"))
end, ": {X} on an enemy always attacks (never switches auto attack off)")
