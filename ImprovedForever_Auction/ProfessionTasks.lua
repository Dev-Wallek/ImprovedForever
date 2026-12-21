-- The tasks of the open profession in a window beside the profession window
-- (docked as Add Task is, TaskCraft.lua): progress and what is still
-- missing, the done ones too until removed. It opens with the profession
-- window while that profession has tasks, closes with it or with its last
-- task, and stays closed once the player closed it, until the profession
-- window opens again. The list is IF.TaskList (AuctionTasksClassic.lua);
-- A crafts the picked task and hands the pad to the profession window, X
-- held removes it, Y opens its menu (Tasks.lua), L2 / R2 switch windows.
local IF = ImprovedForever

local K = IF.ConfigKit
local TK = IF.Tasks

local PT = {}
IF.ProfessionTasks = PT

local W, ROWS, ROW_H = 288, 7, 48

local win = IF.UI.Window("ImprovedForeverProfessionTasks", W, 100)
win:SetFrameStrata("FULLSCREEN_DIALOG")
IF.Focus.Dock(win)
IF.Focus.EscapeClose(win)
PT.win = win

local ids = {}                         -- the recipes of the open profession
local dismissed = false                -- closed by the player until the profession window reopens
local dismissedID                      -- the profession it was closed for
local auto = false                     -- being closed by Update, not by the player

local function Api(name)
    local f = C_TradeSkillUI and C_TradeSkillUI[name]
    if not f then return end
    local ok, value = pcall(f)
    if ok then return value end
end

local function ProfessionID()
    local info = Api("GetBaseProfessionInfo")
    return info and info.professionID
end

local function ReadIds()
    ids = {}
    local ok, all = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    for _, id in ipairs(ok and all or {}) do ids[id] = true end
end

local function Lines()
    local lines = {}
    for _, t in ipairs(TK.Tasks()) do
        if ids[t.recipeID] then lines[#lines + 1] = { task = t } end
    end
    return lines
end

local function Text(t)
    local name = t.name .. "  " .. (t.made or 0) .. "/" .. t.count
    if TK.Done(t) then return name, "|cff5fd35fdone|r" end
    if TK.Ready(t) then return name, "|cff5fd35fready to craft|r" end
    local parts = {}
    for _, e in ipairs(TK.NeedsFor(t)) do
        parts[#parts + 1] = e.missing .. " × " .. TK.ItemName(e.itemID)
    end
    return name, "missing: " .. table.concat(parts, ", ")
end

PT.Text = Text

local list = IF.TaskList(win, W - 28, ROWS, nil, {
    lines = Lines,
    text = Text,
    activate = function(task) TK.Act(task) end,
})
list.frame:SetPoint("TOPLEFT", 14, -30)
list:SetGlyph("DPAD_UD")
PT.list = list

local legend = IF.InputLegend(win)
legend:SetPoint("TOPRIGHT", win, "BOTTOMRIGHT", 0, -6)
local BASE = {
    { "PAD1", "A", "Craft" },
    { "PAD3", "X", "Hold to Remove", hold = true },
    { "PAD4", "Y", "More" },
    { glyph = "DPAD_UD", text = "Task" },
}
local CLOSE = { "PAD2", "B", "Close" }
local NO_HINT = { BASE[1], BASE[2], BASE[3], BASE[4], CLOSE }
local MENU = { { "PAD1", "A", "Select" }, { "PAD2", "B", "Close" } }
local QTY = { { "PAD1", "A", "Set" }, { glyph = "DPAD_LR", text = "1" }, { glyph = "DPAD_UD", text = "5" },
    { "PAD2", "B", "Back" } }
local withHint = {}

local function Prompts()
    local state = TK.MenuState()
    if state then return state == "qty" and QTY or MENU end
    local hint = PT.switch:Hint()
    if not hint then return NO_HINT end
    local id = hint[1] .. hint[3]
    withHint[id] = withHint[id] or { BASE[1], BASE[2], BASE[3], BASE[4], hint, CLOSE }
    return withHint[id]
end

local function Render()
    if not win:IsShown() then return end
    list:Refresh()
    local ok, info = pcall(C_TradeSkillUI.GetBaseProfessionInfo)
    win:SetTitle(((ok and info and info.professionName) or "Profession") .. " tasks")
    -- (the box from its rows: 30 above, 4 + the rows' own 8 below; the window 30 and 14 around it)
    local box = 30 + math.min(#list.lines, ROWS) * ROW_H + 4
    list.frame:SetHeight(box)
    win:SetHeight(30 + box + 14)
    local ours = PT.switch.focus == "ours"
    list:Render(ours)
    IF.Focus.Glow(win, ours)
    if ours and IF.Input.Pad() then legend:Set(Prompts()) else legend:Set(nil) end
end
PT.Render = Render

-- Open while the profession window is up, this profession has a task and the
-- player has not closed it; else closed
function PT.Update()
    -- (before login the character's tasks are not loaded yet)
    if not IF.charDB then return end
    -- (no window for a linked or a guild profession)
    local want = IF.Recipes.WindowUp() and not IF.InCombat()
        and not Api("IsTradeSkillLinked") and not Api("IsTradeSkillGuild")
    -- (while the game swaps the profession the recipes are half built: keep what is shown; closing never waits)
    if want and Api("IsDataSourceChanging") then return end
    if want then
        if dismissed and ProfessionID() ~= dismissedID then dismissed = false end
        want = not dismissed
    end
    if want then
        ReadIds()
        want = #Lines() > 0
    end
    if want and not win:IsShown() then
        win:Show()
    elseif not want and win:IsShown() then
        auto = true
        win:Hide()
        auto = false
    end
    Render()
end

---------------------------------------------------------------------------
-- The pad
---------------------------------------------------------------------------
local catcher = K.NewFrame("Frame", nil, win)
catcher:SetAllPoints(win)
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y",
    PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function TakePad(on)
    if catcher.EnableGamePadButton and not IF.InCombat() then catcher:EnableGamePadButton(on and true or false) end
end

PT.switch = IF.Focus.Switch(win, {
    onChange = function(focus)
        local ours = focus == "ours"
        TakePad(ours)
        IF.Focus.DimNative(win, ours)
        Render()
    end,
})

local function Press(name)
    if TK.MenuState() then return list:Press(name) end
    if name == "LT" or name == "RT" then return PT.switch:Press(name) end
    if list:Press(name) then return end
    if name == "UP" or name == "DOWN" then
        list:Step(name == "UP" and -1 or 1)
    elseif name == "A" then
        local task = list:Picked()
        if task then
            TK.Act(task)
            -- (the profession window gets the pad for its Create)
            PT.switch:Set("game")
        end
    end
    Render()
end

if catcher.EnableGamePadButton then
    catcher:SetScript("OnGamePadButtonDown", function(_, button)
        local name = KEYS[button]
        if name and name ~= "B" then
            Press(name)
            TK.MenuRepeat(name, true)
        end
    end)
    catcher:SetScript("OnGamePadButtonUp", function(_, button)
        local name = KEYS[button]
        list:Release(name)
        TK.MenuRepeat(name, false)
        -- (Circle on its release: the profession window's own Circle would close it)
        if name == "B" then
            if TK.MenuState() then TK.MenuPress("B") else win:Hide() end
        end
    end)
    -- (setting a handler switches input on: off until wanted)
    catcher:EnableGamePadButton(false)
end

win:SetScript("OnUpdate", function() PT.switch:Update() end)
IF.Input.OnChange(Render)
TK.OnChange(PT.Update)
TK.OnMenu(Render)

-- (the profession window has the pad when this opens: the player is in it)
win:HookScript("OnShow", function()
    PT.switch.focus = "game"
    TakePad(false)
    IF.Focus.DimNative(win, false)
end)
win:HookScript("OnHide", function()
    if not auto then
        dismissed = true
        dismissedID = ProfessionID()
    end
    TK.CloseMenu()
    TK.DropRemove()
    PT.switch.focus = "ours"
    TakePad(false)
    IF.Focus.DimNative(win, false)
    IF.Focus.Glow(win, false)
end)

---------------------------------------------------------------------------
-- The profession window and the fight
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("TRADE_SKILL_CLOSE")

local hooked
function PT.Hook()
    local frame = _G.ProfessionsFrame
    if not frame or hooked == frame then return end
    hooked = frame
    frame:HookScript("OnShow", PT.Update)
    frame:HookScript("OnHide", function()
        dismissed = false
        PT.Update()
    end)
    if frame:IsShown() then PT.Update() end
end

events:SetScript("OnEvent", function(_, event, addon)
    if event == "ADDON_LOADED" then
        if addon == "Blizzard_Professions" then PT.Hook() end
    elseif event == "TRADE_SKILL_LIST_UPDATE" then
        if win:IsShown() or IF.Recipes.WindowUp() then PT.Update() end
    elseif event == "TRADE_SKILL_CLOSE" then
        dismissed = false
        if win:IsShown() then
            auto = true
            win:Hide()
            auto = false
        end
    elseif win:IsShown() then
        auto = true
        win:Hide()
        auto = false
    end
end)
PT.Hook()
