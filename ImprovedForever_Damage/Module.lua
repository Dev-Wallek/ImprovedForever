-- Improved Forever: Damage. Your fights, each read from Forever's damage
-- meter once it is over (Damage.lua) and shown in a window (DamageWindow.lua).
local IF = ImprovedForever

IF.AddModule({ key = "damage", label = "Damage", icon = IF.TEX .. "ic_mod_threat", addon = ... })

IF.AddCommand("damage", function() IF.Damage.Toggle() end, ": your fights and damage")
