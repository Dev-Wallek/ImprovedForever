-- Improved Forever: What now? The zone's quests as a short round from the
-- player, stations on the zone's map (WhatNowWindow.lua).
local IF = ImprovedForever

IF.AddModule({ key = "whatnow", label = "What now?", icon = "Interface\\Icons\\INV_Misc_Map_01", addon = ... })

IF.AddCommand("whatnow", function() IF.WhatNow.Toggle() end, ": the quests to do next, station by station")
