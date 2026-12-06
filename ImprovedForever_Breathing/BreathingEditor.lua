-- The Breathing tab (IF.SettingsPage, SettingsPage.lua): the line on / off,
-- its thickness and opacity. Module.lua does the work.
local IF = ImprovedForever

local BR = IF.Breathing
local Item, OnOff = IF.SettingsItem, IF.SettingsOnOff

local function Set(key, value)
    BR.Settings()[key] = value
    BR.Apply()
end

local function Slide(key, label, tip, min, max, step, unit)
    return {
        key = key, group = "line", label = label, tip = tip,
        slider = {
            min = min, max = max, step = step, default = BR.DEFAULTS[key],
            get = function() return BR.Settings()[key] end,
            set = function(n) Set(key, n) end,
            format = function(n) return n .. unit end,
        },
    }
end

local ITEMS = {
    Item({
        key = "on", group = "line", label = "Breathing line",
        tip = "A line at the screen's left edge to breathe along with: in while it grows (5.5 seconds), out while "
            .. "it shrinks (5.5 seconds), without holding your breath.",
    }, OnOff(function() return BR.Settings().on end, function(on) Set("on", on) end, "Breathing line")),
    Slide("width", "Thickness", "How thick the line is, in pixels.", 1, 10, 1, ""),
    Slide("opacity", "Opacity", "How strong the line is when you've breathed in. Breathed out, it's half as strong.",
        10, 100, 5, "%"),
}

local GROUPS = {
    { key = "line", label = "Line" },
}

BR.Editor = IF.SettingsPage({ key = "breathing", label = "Breathing", module = "breathing", order = 39, peek = true },
    GROUPS, ITEMS)
