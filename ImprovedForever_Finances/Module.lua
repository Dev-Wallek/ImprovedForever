-- Improved Forever: Finances. Your money in and out, read from the core's ledger
-- (Finances.lua) and shown in a window (FinancesWindow.lua).
local IF = ImprovedForever

IF.AddModule({ key = "finances", label = "Finances", icon = IF.TEX .. "ic_mod_auction", addon = ... })

IF.AddCommand("finances", function() IF.Finances.Toggle() end, ": your money in and out")
