-- The auction house window's Settings tab (AuctionBuyClassic.lua's window):
-- the module's settings (AuctionEditor.lua), drawn as the configuration
-- window draws its own (SettingsPage.lua): their groups down the left (L1 /
-- R1, the left stick), each setting with what it does under its name.
-- Triangle puts the picked one back to its default.
local IF = ImprovedForever

local K = IF.ConfigKit
local A = IF.Auction
local BY = IF.AuctionBuy
local menu = IF.Menu
local G = IF.AuctionEditor

local Glyph = function(key) return BY.Glyph(key) end

local ST = { key = "settings", label = "Settings", icon = "Interface\\Icons\\INV_Misc_Gear_01" }
local f

function ST.Build(parent)
    f = K.NewFrame("Frame", nil, parent)
    -- (the form keeps 8 px inside: in line with the other pages' panels)
    f:SetPoint("TOPLEFT", 6, -22)
    f:SetPoint("BOTTOMRIGHT", -8, 28)
    f:Hide()
    G:Build(K.NewFrame("Frame", nil, f))
    return f
end

function ST.Render()
    G:Render()
    -- (what the form has to say, in its own line)
    local toast = menu.toast
    if toast then
        local c = toast.color
        G.frame.status:SetText(format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) .. toast.text .. "|r")
    end
end

function ST.Show()
    f:Show()
    G:Show()
end

function ST.Hide()
    menu.Disarm()
    G:Hide()
    f:Hide()
end

function ST.Press(name)
    if menu.armed and name == "B" then
        menu.Disarm()
        BY.Render()
        return true
    end
    if name == "LB" or name == "RB" then name = name == "LB" and "LT" or "RT" end
    local item = G:Item()
    if name == "Y" then
        local default = item and A.DEFAULTS[item.key]
        if default ~= nil and G.zone == "fields" then
            item.choose(item.onoff and (default and "on" or "off") or tostring(default))
            BY.Render()
        end
        return true
    end
    return G:Press(name)
end

function ST.StickStep(dir)
    G:StickStep(dir)
    BY.Render()
end

function ST.Hints()
    if G.zone == "dropdown" then
        return Glyph("DPAD_UD") .. " Move   " .. Glyph("A") .. " Choose   " .. Glyph("B") .. " Close list"
    end
    return Glyph("LB") .. " " .. Glyph("RB") .. " Group   " .. Glyph("DPAD_UD") .. " Setting   " .. Glyph("DPAD_LR")
        .. " Change   " .. Glyph("A") .. " Choose   " .. Glyph("Y") .. " Default   " .. Glyph("B") .. " Close"
end

-- The form draws itself through the configuration window's menu.Render
hooksecurefunc(menu, "Render", function()
    if f and f:IsVisible() then BY.Render() end
end)

BY.AddPage(ST)
