-- The run as a field in the Panel (when the Panel is there): its worth and gold an hour.
-- A click opens the window, a right-click restarts the run.
local IF = ImprovedForever
if not IF.Panel then return end
local Lo = IF.Loot

-- Coins even for 0, unlike the window's dim "-"
local function Money(copper, rough)
    return (rough and "~" or "") .. IF.ItemValue.Money(copper)
end

local function Update() IF.Panel.Update("loot") end

IF.Panel.Add({
    key = "loot", label = "Loot run", side = "right", icon = IF.TEX .. "ic_mod_gather",
    events = { "PLAYER_ENTERING_WORLD" },
    text = function()
        local run = Lo.Run()
        return Money(run.value, run.rough) .. "  ·  " .. (run.rate and (Money(run.rate, run.rough) .. "/h") or "-")
    end,
    tip = function(tip)
        local run = Lo.Run()
        tip:AddLine("Loot run")
        tip:AddDoubleLine("Time", Lo.Duration(run.s), 1, 1, 1, 1, 1, 1)
        tip:AddDoubleLine("Worth", Money(run.value, run.rough), 1, 1, 1, 1, 1, 1)
        tip:AddDoubleLine("Vendor", Money(run.vendor, run.rough), 1, 1, 1, 1, 1, 1)
        tip:AddDoubleLine("Place", Lo.PlaceName(run), 1, 1, 1, 1, 1, 1)
        tip:AddLine("Click: open the window · Right-click: restart the run", 0.6, 0.6, 0.6)
    end,
    click = function(button)
        if button == "RightButton" then
            Lo.Restart()
            IF.Print("loot run restarted.")
            Update()
        elseif Lo.Toggle then
            Lo.Toggle()
        end
    end,
})

-- Set again as the run changes: a loot, the window closing, a new place (Handle), the
-- ten-second tick (its ticker takes Lo.Tick at login, after this hook), a restart and coins
-- (Loot's own OnBook listener comes first in the ledger's list)
hooksecurefunc(Lo, "Handle", Update)
hooksecurefunc(Lo, "Tick", Update)
hooksecurefunc(Lo, "Restart", Update)
IF.Ledger.OnBook(Update)
