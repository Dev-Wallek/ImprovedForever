-- The Minimap tab, a tab of settings (IF.SettingsPage, SettingsPage.lua): the
-- square minimap, and loot and gathering. Minimap.lua and Highlight.lua do the work.
local IF = ImprovedForever

local MM = IF.Minimap
local Item, OnOff = IF.SettingsItem, IF.SettingsOnOff

local function S()
    return MM.Settings()
end

local ITEMS = {
    Item({
        key = "interactIcons", group = "highlight", label = "All interact icons",
        tip = "An icon over every corpse, chest, herb, ore and quest object the interact key reaches, not only"
            .. " the usual ones (the game's Interact icons: show all). Icons show near you, not over everything"
            .. " in sight. Off sets back what you had before.",
    }, OnOff(function() return S().interactIcons end, function(on)
        S().interactIcons = on
        MM.Highlight.Apply()
    end, "All interact icons")),
    Item({
        key = "trackGathering", group = "highlight", label = "Track your gathering",
        tip = "Keeps Find Herbs and Find Minerals on for the gathering skills you have, whatever their level.",
    }, OnOff(function() return S().trackGathering end, function(on)
        S().trackGathering = on
        MM.Highlight.Apply()
    end, "Track your gathering")),
    Item({
        key = "square", group = "look", label = "Square minimap",
        tip = "The minimap square instead of round, in a square frame. Addon buttons on its edge follow"
            .. " when the addon asks the minimap's shape. Round while the game's Rotate Minimap option is on,"
            .. " square again once it's off.",
    }, OnOff(function() return S().square end, function(on)
        S().square = on
        MM.ApplySquare()
        if on and GetCVarBool("rotateMinimap") then
            IF.Print("square minimap: stays round while the game's Rotate Minimap option is on (a turning map"
                .. " keeps its circle); square once you turn rotating off.")
        end
    end, "Square minimap")),
}

local GROUPS = {
    { key = "look", label = "Look" },
    { key = "highlight", label = "Loot and gathering" },
}

IF.MinimapEditor = IF.SettingsPage({ key = "minimap", label = "Minimap", module = "minimap", order = 40 }, GROUPS, ITEMS)
