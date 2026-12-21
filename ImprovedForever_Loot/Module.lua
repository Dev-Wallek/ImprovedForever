-- Improved Forever: Loot. What your looting is worth, counted in Loot.lua, shown in LootWindow.lua and, as a Panel field, in LootPanel.lua.
local IF = ImprovedForever

IF.AddModule({ key = "loot", label = "Loot", icon = IF.TEX .. "ic_mod_gather", addon = ... })
IF.AddCommand("loot", function() IF.Loot.Toggle() end, ": what your looting is worth")
