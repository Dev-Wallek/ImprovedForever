-- Improved Forever: Breathing. A thin line at the screen's left edge to
-- breathe along with: it grows up and down from the middle while you breathe
-- in, shrinks back while you breathe out, at an even speed and without a pause.
-- Its tab: BreathingEditor.lua.
local IF = ImprovedForever

IF.AddModule({ key = "breathing", label = "Breathing", icon = IF.TEX .. "ic_mod_breathing", addon = ... })

local BR = {}
IF.Breathing = BR

BR.DEFAULTS = {
    on = true,
    width = 3,      -- the line's thickness
    opacity = 70,   -- in percent, breathed in (breathed out: half of it)
}

function BR.Settings()
    IF.db.breathing = IF.db.breathing or {}
    local s = IF.db.breathing
    for k, v in pairs(BR.DEFAULTS) do
        if s[k] == nil then s[k] = v end
    end
    return s
end

local BREATH = 5.5              -- seconds in, and as many out
local SHORT, LONG = 0.05, 0.6   -- the line's length, as shares of the screen's height
local EDGE_X = 8
local TIP = 12                  -- the soft end's length
local R, G, B = 0.45, 0.85, 0.8

-- (no parent: it stays while the game hides its UI, UIParent)
local screen = CreateFrame("Frame", nil, nil)
screen:SetFrameStrata("BACKGROUND")
screen:SetPoint("TOPLEFT")
screen:SetPoint("BOTTOMLEFT")
screen:SetWidth(1)
screen:Hide()

local line = CreateFrame("Frame", nil, screen)
line:SetPoint("LEFT", EDGE_X, 0)

local function Piece(bottomAlpha, topAlpha)
    local t = line:CreateTexture(nil, "BACKGROUND")
    t:SetTexture("Interface\\Buttons\\WHITE8x8")
    t:SetGradient("VERTICAL", CreateColor(R, G, B, bottomAlpha), CreateColor(R, G, B, topAlpha))
    return t
end

local top = Piece(1, 0)
top:SetPoint("TOPLEFT")
top:SetPoint("TOPRIGHT")
top:SetHeight(TIP)
local bottom = Piece(0, 1)
bottom:SetPoint("BOTTOMLEFT")
bottom:SetPoint("BOTTOMRIGHT")
bottom:SetHeight(TIP)
local middle = Piece(1, 1)
middle:SetPoint("TOPLEFT", top, "BOTTOMLEFT")
middle:SetPoint("BOTTOMRIGHT", bottom, "TOPRIGHT")

local opacity

-- How far breathed in at a time, 0 to 1
function BR.Share(time)
    local t = time % (2 * BREATH) / BREATH
    return t < 1 and t or 2 - t
end

screen:SetScript("OnUpdate", function(self)
    local share = BR.Share(GetTime())
    line:SetHeight(self:GetHeight() * (SHORT + (LONG - SHORT) * share))
    line:SetAlpha(opacity * (1 + share) / 2)
end)

function BR.Apply()
    local s = BR.Settings()
    opacity = s.opacity / 100
    line:SetWidth(s.width)
    screen:SetShown(s.on)
end

IF.OnLogin(BR.Apply)
