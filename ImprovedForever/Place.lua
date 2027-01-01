-- A spell waiting for a place on the ground (a campfire kit, an area spell)
-- is placed with A (Cross, PAD1). The game confirms one only with a left
-- click and has no press for it on the pad outside its raid markers, so A is
-- that click while the circle is up. B cancels it, the game's own press.
-- Out of combat only: bindings can't change in it.
local _, IF = ...

local KEY = "PAD1"

local owner = CreateFrame("Frame")
local bound = false

-- (one waiting for an item, as an enchant or a poison does, is the bags' own)
local function Wanted()
    return SpellIsTargeting() and not (SpellCanTargetItem() or SpellCanTargetItemID())
        and IF.Binds.PadOverrides()
end

local function Bind(want)
    if want == bound then return end
    bound = want
    if want then
        SetOverrideBinding(owner, true, KEY, "CAMERAORSELECTORMOVE")
    else
        ClearOverrideBindings(owner)
    end
end

-- Runs from the cast's start until A is the game's again
local watch = CreateFrame("Frame")
watch:Hide()
watch:SetScript("OnUpdate", function()
    -- (never while held: the press and its release go to the same binding)
    if IF.InCombat() or IsKeyDown(KEY) then return end
    local want = Wanted()
    Bind(want)
    if not want then watch:Hide() end
end)

watch:RegisterEvent("CURRENT_SPELL_CAST_CHANGED")
watch:RegisterEvent("PLAYER_REGEN_DISABLED")
watch:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- (just before the lockdown: else A stayed the click for the whole fight)
        Bind(false)
    elseif IF.db then
        watch:Show()
    end
end)
