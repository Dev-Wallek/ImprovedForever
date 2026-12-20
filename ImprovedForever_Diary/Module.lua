-- Improved Forever: Diary. Your days as a timeline: kept (Diary.lua) and
-- shown in a window (DiaryWindow.lua).
local IF = ImprovedForever

IF.AddModule({ key = "diary", label = "Diary", icon = IF.TEX .. "ic_mod_journal", addon = ... })

IF.AddCommand("diary", function() IF.Diary.Toggle() end, ": your days, level by level")
