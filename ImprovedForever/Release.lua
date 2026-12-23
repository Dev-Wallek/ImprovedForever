-- A held button let go is let go for the game too. The game turns its
-- crossbar page (L2 / R2) and its targeting (L1 / R1) back, and lets an
-- action button up, only when its own binding hears the release. A press or
-- release that went to a button or window of ours never gets there, and an
-- action slot changing meanwhile turns the page by the key held: it would
-- stay. Whatever took the release, it is made good here (docs/taint.md):
-- page and targeting by events the game's own handlers answer, an action
-- button by its look alone; the game's tables are only read.
local _, IF = ...

local TARGET_CVAR = "GamepadSwapFriendlyTargetActions"

local function Down(a, b)
    return IsKeyDown(a) or IsKeyDown(b)
end

-- The crossbar page: resting (no trigger held), paged (last seen with one held)
local resting, paged

-- (any slot changing makes the crossbar read its triggers again; one with an
-- action, as an empty one may not change)
local function TurnBack()
    for slot = 1, 120 do
        if HasAction(slot) then return C_ActionBar.ForceUpdateAction(slot) end
    end
end

local function Page()
    local main = GamepadMainActionBarFrame
    local bar = main and main.PageUnit and main.PageUnit.activeBar
    if Down("PADLTRIGGER", "PADRTRIGGER") then
        paged = bar
        return
    end
    local stuck = paged and bar == paged and bar ~= resting
    paged = nil
    if stuck then
        IF.Note("crossbar page left by a release of ours: turned back")
        TurnBack()
    else
        resting = bar
    end
end

-- The targeting: the game drops it as one of its options changes, so one is
-- turned over and straight back (out of combat, once per hold; as a toggle it
-- stays without the key)
local dropped = false
local function Targeting()
    if not (GamepadMode and GamepadMode.IsTargetingModifierDown) then return end
    if not (GamepadMode.IsTargetingModifierDown() or GamepadMode.IsHUDBindingModifierDown()) then
        dropped = false
        return
    end
    if dropped or IF.InCombat() or C_CVar.GetCVar("GamepadHudModifierUsesToggle") == "1"
        or GamepadMode.IsBindingDown("GAMEPADLEFTTARGETMODIFIER")
        or GamepadMode.IsBindingDown("GAMEPADRIGHTTARGETMODIFIER") then
        return
    end
    dropped = true
    local was = C_CVar.GetCVar(TARGET_CVAR)
    if not was then return end
    IF.Note("targeting left by a release of ours: dropped")
    C_CVar.SetCVar(TARGET_CVAR, was == "1" and "0" or "1")
    C_CVar.SetCVar(TARGET_CVAR, was)
end

-- The action buttons: the game keeps who was pressed until it hears the
-- release; one still pushed with its key up is drawn up (out of combat: the
-- buttons are protected)
local function BindingDown(name)
    for _, key in ipairs({ GetBindingKey(name) }) do
        if IsKeyDown(key) then return true end
    end
    return false
end

local function Buttons()
    local main = GamepadMainActionBarFrame
    local owners = main and main.buttonOwners
    if not owners or IF.InCombat() then return end
    for i = 1, 8 do
        local owner = owners[i] and owners[i].LeftButton
        local state = owner and owner:GetButtonState()
        if state and not IF.Secret(state) and state == "PUSHED" and owner:IsEnabled()
            and not BindingDown("GAMEPADACTIONBUTTON" .. i) then
            IF.Note("action button left pushed by a release of ours: let up")
            owner:SetButtonState("NORMAL")
        end
    end
end

local watch = CreateFrame("Frame")
watch:SetScript("OnUpdate", function()
    Page()
    Targeting()
    Buttons()
end)
