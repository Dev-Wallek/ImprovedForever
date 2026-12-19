-- The panel's weapon skill: of the weapons you wear, the lowest skill
-- still under its most (its rank, its most, the weapon's icon); gone when
-- every worn one is at its most or none is known
local IF = ImprovedForever

local SLOTS = { 16, 17, 18 }   -- main hand, off hand, ranged

-- The weapon item subclass -> its skill line
local SKILL_LINES = {
    [0] = 44, [1] = 172, [2] = 45, [3] = 46, [4] = 54, [5] = 160, [6] = 229, [7] = 43,
    [8] = 55, [10] = 136, [13] = 473, [15] = 173, [16] = 176, [18] = 226, [19] = 228,
}

-- { name, rank, max, icon } of the lowest below its most, or nil
local function Lowest()
    local instant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    if not instant then return nil end
    local lowest
    for _, slot in ipairs(SLOTS) do
        local item = GetInventoryItemID("player", slot)
        local _, _, _, _, _, class, subclass = instant(item or 0)
        local line = class == 2 and SKILL_LINES[subclass] or nil   -- weapons only, not shields or relics
        local rank, max, _, name
        if line then rank, max, _, name = IF.GameData.SkillLine(line) end
        if rank and rank < max and (not lowest or rank < lowest[2]) then
            lowest = { name or "?", rank, max, GetInventoryItemTexture("player", slot) }
        end
    end
    return lowest
end
IF.Panel.WeaponSkill = Lowest

IF.Panel.Add({
    key = "weaponskill", label = "Weapon skill",
    icon = function()
        local skill = Lowest()
        return skill and skill[4] or nil
    end,
    events = { "PLAYER_ENTERING_WORLD", "SKILL_LINES_CHANGED", "PLAYER_EQUIPMENT_CHANGED" },
    text = function()
        local skill = Lowest()
        return skill and ("%s %d / %d"):format(skill[1], skill[2], skill[3]) or nil
    end,
    tip = function(tip)
        tip:AddLine("Weapon skill")
        local skill = Lowest()
        if skill then tip:AddDoubleLine(skill[1], skill[2] .. " / " .. skill[3], 1, 1, 1, 1, 1, 1) end
    end,
})
