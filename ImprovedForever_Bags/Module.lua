-- Improved Forever: Bags & Bank. Every character of yours writes down its
-- bags, what it wears and, at the banker, its bank (Record.lua, ImprovedForeverBagsDB);
-- a window like the game's bags shows them, any character's, anywhere
-- (Window.lua). Only to look at: the items themselves stay the game's.
local IF = ImprovedForever

IF.AddModule({ key = "bags", label = "Bags & Bank", icon = IF.TEX .. "ic_mod_bags", addon = ... })

local BG = {}
IF.Bags = BG

-- One slot as kept: "6948", "2589:20" (its count), or, when the item
-- carries more than its ID (an enchant, gems, random stats, bonuses), its item
-- string and "#count" ("item:2036::::::1018:...#1"). Free of the game's API.
function BG.Slot(itemID, count, link)
    local itemString = link and link:match("|H(item:[^|]+)|h")
    if itemString then
        local f = {}
        for v in (itemString .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
        -- (3: enchant, 4 to 7: gems, 8: suffix, 14: how many bonus IDs follow)
        for _, i in ipairs({ 3, 4, 5, 6, 7, 8, 14 }) do
            if f[i] and f[i] ~= "" and f[i] ~= "0" then
                return itemString .. (count > 1 and ("#" .. count) or "")
            end
        end
    end
    return count > 1 and (itemID .. ":" .. count) or tostring(itemID)
end

-- A kept slot back: itemID, count, link (the item string, or nil)
function BG.Unslot(s)
    local itemString, count = s:match("^(item:[^#]+)#?(%d*)$")
    if itemString then
        return tonumber(itemString:match("^item:(%d+)")), tonumber(count) or 1, itemString
    end
    local id, n = s:match("^(%d+):?(%d*)$")
    return tonumber(id), tonumber(n) or 1, nil
end
