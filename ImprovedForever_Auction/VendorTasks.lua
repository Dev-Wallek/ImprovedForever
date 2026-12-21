-- The vendor's Tasks: with a merchant's window open and tasks
-- (Tasks.lua) needing something it sells, "Tasks" joins its button
-- legend on Triangle (free there; watched, not taken: a frame of ours in
-- the game's prompt template after its last prompt). Triangle opens a
-- panel beside the window that takes the pad, laid out as the auction
-- house's Tasks tab (AuctionTasksClassic.lua): the tasks down the left (its own
-- list, IF.TaskList: "All tasks", each task, the ready ones), on the right
-- what the picked one (or all) still needs that this vendor sells, how
-- many and what they cost here. The D-pad: left / right the column, up /
-- down the pick in it. Cross buys the picked item, Triangle all
-- of them (in the tasks' column, with a task picked: Square held removes it,
-- Triangle opens its menu, as at the auction house), Circle closes.
local IF = ImprovedForever

local K = IF.ConfigKit
local KC = K.C
local A = IF.Auction
local TK = IF.Tasks
local BY = IF.AuctionBuy

local VT = {}
IF.VendorTasks = VT

local KEY = "PAD4"
local TASKS_W, ITEMS_W, ROW_H, ROWS = 204, 360, 48, 7
local W = 14 + TASKS_W + 10 + ITEMS_W + 14
local H = 30 + ROWS * ROW_H + 14

local function Glyph(key, size)
    return IF.GlyphText(key, size or 22)
end

---------------------------------------------------------------------------
-- What this vendor sells that the picked task (nil: all) misses: { itemID,
-- index, missing, unit (copper an item), bundle (items a purchase), buy
-- (in whole bundles), name, icon, quality }
---------------------------------------------------------------------------
local function Wanted(task)
    local list = {}
    if not (GetMerchantNumItems and GetMerchantItemID and C_MerchantFrame) then return list end
    local missing = {}
    for _, e in ipairs(TK.NeedsFor(task)) do missing[e.itemID] = e.missing end
    for i = 1, GetMerchantNumItems() or 0 do
        local id = GetMerchantItemID(i)
        local need = id and missing[id]
        if need then
            local info = C_MerchantFrame.GetItemInfo(i)
            -- (gold only: never one with an extended cost)
            if info and info.isPurchasable and not info.hasExtendedCost and (info.price or 0) > 0 then
                local bundle = math.max(1, info.stackCount or 1)
                local _, _, quality = ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(id)
                list[#list + 1] = {
                    itemID = id, index = i, missing = need, bundle = bundle, unit = info.price / bundle,
                    name = info.name or TK.ItemName(id), icon = info.texture, quality = quality,
                    -- (what a purchase in whole bundles comes to)
                    buy = math.ceil(need / bundle) * bundle,
                }
                missing[id] = nil
            end
        end
    end
    return list
end

---------------------------------------------------------------------------
-- The panel
---------------------------------------------------------------------------
local ok, panel = pcall(K.NewFrame, "Frame", "ImprovedForeverVendorTasks", UIParent, "DefaultPanelFlatTemplate")
if not ok then
    panel = K.NewFrame("Frame", "ImprovedForeverVendorTasks", UIParent, "BackdropTemplate")
    panel:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
end
panel:SetSize(W, H)
panel:SetFrameStrata("DIALOG")
panel:EnableMouse(true)
panel:SetClampedToScreen(true)
panel:Hide()
ImprovedForever.Focus.EscapeClose(panel)
-- Where it sits: as the game's own panels, along the top beside the open
-- windows, again as they come and go (ImprovedForever's Focus.lua)
IF.Focus.Dock(panel)
local titleText = panel.TitleContainer and panel.TitleContainer.TitleText
if not titleText then
    titleText = K.Text(panel, 13, KC.title)
    titleText:SetPoint("TOP", 0, -8)
end

VT.column = "items"                    -- the list the D-pad works
VT.sel, VT.list = 1, {}

-- Left: the tasks (the auction house's list)
local tasks = IF.TaskList(panel, TASKS_W, ROWS - 1, function()
    VT.column, VT.sel = "tasks", 1
    VT.Render()
end)
tasks.frame:SetPoint("TOPLEFT", 14, -30)
tasks.frame:SetPoint("BOTTOMLEFT", 14, 14)
tasks:SetGlyph("DPAD_UD")
VT.tasks = tasks

-- Right: what this vendor sells for it, the hold box under it
local box = BY.Panel(panel, 0.4)
box:SetPoint("TOPLEFT", 14 + TASKS_W + 10, -30)
box:SetPoint("BOTTOMRIGHT", -14, 14)
local boxTitle = K.ChatText(box, 12, KC.dimGold)
boxTitle:SetPoint("TOP", 0, -10)
local empty = K.ChatText(box, 13, KC.grey)
empty:SetPoint("CENTER", 0, 20)
empty:SetWidth(ITEMS_W - 40)
empty:SetJustifyH("CENTER")
local rows = {}
local hovered                          -- (the row under the mouse: its tooltip up)
local function ItemTip(w)
    GameTooltip:SetOwner(panel, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("TOPLEFT", panel, "TOPRIGHT", 8, 0)
    GameTooltip:SetMerchantItem(w.index)
    GameTooltip:Show()
end
for i = 1, ROWS - 2 do
    local r = BY.ItemRow(box, ITEMS_W - 16, ROW_H - 4, ITEMS_W - 16 - 50 - 110)
    r:SetPoint("TOPLEFT", 8, -30 - (i - 1) * ROW_H)
    r:SetScript("OnClick", function(self)
        if self.index then
            VT.column, VT.sel = "items", self.index
            VT.Render()
        end
    end)
    -- (with the mouse: its tooltip while over it)
    r:HookScript("OnEnter", function(self)
        local w = self.index and VT.list[self.index]
        if IF.Input.Pad() or not w then return end
        hovered = self
        ItemTip(w)
    end)
    r:HookScript("OnLeave", function(self)
        if hovered ~= self then return end
        hovered = nil
        VT.Render()
    end)
    rows[i] = r
end
local hold = BY.ActBox(box)
hold:SetPoint("BOTTOMLEFT", 8, 8)
hold:SetPoint("BOTTOMRIGHT", -8, 8)

-- The button legend under the panel
local legend = K.NewFrame("Frame", nil, panel, "BackdropTemplate")
legend:SetPoint("TOPRIGHT", panel, "BOTTOMRIGHT", 0, -6)
legend:SetHeight(36)
legend:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
legend:SetBackdropColor(0.05, 0.04, 0.03, 0.92)
legend:SetBackdropBorderColor(0.45, 0.38, 0.25, 1)
local hints = legend:CreateFontString(nil, "OVERLAY", "GameFontNormal")
hints:SetPoint("CENTER")
-- With the mouse: no legend; Buy All beside the buy box (which buys
-- the picked one), the game's close button in the corner
local MOUSE_W = 150
local mouseBar = K.NewFrame("Frame", nil, box)
mouseBar:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
mouseBar:SetSize(MOUSE_W, 34)
local buyAll = BY.Button(mouseBar, "Buy All", function() VT.Buy(true) end, MOUSE_W)
buyAll:SetPoint("RIGHT")
buyAll:SetHeight(34)
do
    local made, close = pcall(K.NewFrame, "Button", nil, panel, "UIPanelCloseButton")
    if made and close then
        close:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 1, 0)
        close:SetFrameLevel(panel:GetFrameLevel() + 10)
        close:SetScript("OnClick", function() VT.Close() end)
    end
end

local function Sum(list)
    local sum = 0
    for _, w in ipairs(list) do sum = sum + w.unit * w.buy end
    return sum
end

function VT.Render()
    if not panel:IsShown() then return end
    titleText:SetText("Tasks")
    tasks:Refresh()
    local list = Wanted(tasks:Picked())
    VT.list = list
    VT.sel = math.max(1, math.min(VT.sel, #list))
    tasks:Render(VT.column == "tasks", #Wanted(nil) .. " sold here")
    local mouse = not IF.Input.Pad()
    boxTitle:SetText((VT.column == "items" and not mouse and Glyph("DPAD_UD", 18) .. " " or "") .. "Sold here"
        .. (tasks:Picked() and (" for " .. tasks:Picked().name) or ""))
    empty:SetShown(#list == 0)
    empty:SetText(#TK.Tasks() == 0 and "No tasks yet" or "Nothing this vendor sells for it")
    local top = math.max(1, VT.sel - #rows + 1)
    local fr, fg, fb = BY.FocusColor()
    for i, r in ipairs(rows) do
        local index = top + i - 1
        local w = list[index]
        r:SetShown(w ~= nil)
        if w then
            r.index = index
            r:Fill({
                icon = w.icon, quality = w.quality, name = w.name,
                line = "buy " .. w.buy .. "  ·  " .. A.Money(w.unit) .. " each"
                    .. (w.bundle > 1 and ("  ·  in " .. w.bundle .. "s") or ""),
                price = A.Money(w.unit * w.buy),
            })
            r.focus:SetShown(index == VT.sel)
            r.focus:SetVertexColor(fr, fg, fb, VT.column == "items" and 1 or 0.35)
        end
    end
    local pick = list[VT.sel]
    hold:SetShown(pick ~= nil)
    if pick then hold:Set((mouse and "" or Glyph("A") .. " ") .. "Buy", A.Money(pick.unit * pick.buy)) end
    -- (its own focus glow and legend while it has the pad, as the game's
    -- windows; L2 or R2, by the side it's on, to the merchant's window)
    local ours = VT.switch.focus == "ours"
    IF.Focus.Glow(panel, ours)
    legend:SetShown(ours and not mouse)
    mouseBar:SetShown(mouse and #list > 1)
    -- (the buy box clear of it)
    hold:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", (mouse and #list > 1) and -(8 + MOUSE_W + 6) or -8, 8)
    local label, key = VT.switch:Behind()
    local taskKeys = (VT.column == "tasks" or TK.MenuState()) and tasks:Hints(Glyph) or ""
    if TK.MenuState() then
        hints:SetText(taskKeys)
    else
        -- (a task picked: its keys in place of Buy All, which is Y's in the items' column)
        hints:SetText(Glyph("DPAD_LR") .. " Tasks / Items   " .. Glyph("DPAD_UD") .. " Move   "
            .. (#list > 0 and (Glyph("A") .. " Buy   " .. (taskKeys == "" and (Glyph("Y") .. " Buy All   ") or "")) or "")
            .. taskKeys
            .. (label and (Glyph(key) .. " " .. label .. "   ") or "")
            .. Glyph("B") .. " Close")
    end
    legend:SetWidth(math.max(W, hints:GetStringWidth() + 28))
    -- The picked one's tooltip, beside the panel (a row's under the mouse
    -- first)
    local w = list[VT.sel]
    if hovered and hovered:IsMouseOver() and mouse then
        return
    elseif w then
        ItemTip(w)
    elseif GameTooltip:GetOwner() == panel then
        GameTooltip:Hide()
    end
end

---------------------------------------------------------------------------
-- Buying
---------------------------------------------------------------------------
-- Right after opening (by Triangle, Buy All here) and after a buy (the
-- bags not counted again yet) a press buys nothing: a double press would
local BUY_GAP = 0.5
local buyFrom = 0

local function BuyOne(w)
    local left = w.buy
    local max = (GetMerchantItemMaxStack and GetMerchantItemMaxStack(w.index)) or left
    max = math.max(w.bundle, max)
    while left > 0 do
        local n = math.min(left, max)
        BuyMerchantItem(w.index, n)
        left = left - n
    end
end

-- The picked one bought, or all of them (short of money: said, none)
function VT.Buy(all)
    local list = all and VT.list or { VT.list[VT.sel] }
    if #list == 0 or GetTime() < buyFrom then return end
    if IF.InCombat() or not (_G.MerchantFrame and _G.MerchantFrame:IsShown()) then return end
    if Sum(list) > GetMoney() then
        IF.Print("not enough money for that.")
        return
    end
    buyFrom = GetTime() + BUY_GAP
    for _, w in ipairs(list) do BuyOne(w) end
    PlaySound(SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND or 120)
    C_Timer.After(0.4, VT.Render)
end

-- (the mouse: a click on the box buys the picked one)
hold.onDown = function()
    VT.column = "items"
    VT.Buy()
end
-- (the wheel: the item above / below)
do
    local wheel = { box }
    for _, r in ipairs(rows) do wheel[#wheel + 1] = r end
    BY.Wheel(wheel, function(dir)
        VT.column = "items"
        VT.sel = math.max(1, math.min(#VT.list, VT.sel + dir))
        VT.Render()
    end)
end

panel:SetScript("OnUpdate", function() VT.switch:Update() end)

---------------------------------------------------------------------------
-- Opening, the pad
---------------------------------------------------------------------------
local catcher = K.NewFrame("Frame", nil, panel)
catcher:SetAllPoints(panel)
local KEYS = { PADDUP = "UP", PADDDOWN = "DOWN", PADDLEFT = "LEFT", PADDRIGHT = "RIGHT",
    PAD1 = "A", PAD2 = "B", PAD3 = "X", PAD4 = "Y", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }

local function TakePad(on)
    if catcher.EnableGamePadButton and not IF.InCombat() then catcher:EnableGamePadButton(on and true or false) end
end

-- Which has the pad: the panel or the merchant's window (L2 / R2 between
-- them, as the game's windows pass it: ImprovedForever's Focus.lua)
VT.switch = IF.Focus.Switch(panel, {
    onChange = function(focus)
        local ours = focus == "ours"
        TakePad(ours)
        IF.Focus.DimNative(panel, ours)
        VT.Render()
    end,
})

-- (a task's menu open: every key is its; the tasks' column: X held and Y
-- are the picked task's, Y in the items' column buys all)
local function Press(name)
    if TK.MenuState() then return tasks:Press(name) end
    if VT.column == "tasks" and tasks:Press(name) then return end
    if name == "LT" or name == "RT" then return VT.switch:Press(name) end
    if name == "LEFT" or name == "RIGHT" then
        VT.column = name == "LEFT" and "tasks" or "items"
    elseif name == "UP" or name == "DOWN" then
        local dir = name == "UP" and -1 or 1
        if VT.column == "tasks" then
            if tasks:Step(dir) then VT.sel = 1 end
        else
            VT.sel = VT.sel + dir
        end
    elseif name == "A" or name == "Y" then
        return VT.Buy(name == "Y")
    else
        return
    end
    VT.Render()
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
        tasks:Release(name)
        TK.MenuRepeat(name, false)
        -- (Circle on its release: the merchant window's own Circle would close it;
        -- a menu open: it is the menu's)
        if name == "B" then
            if TK.MenuState() then TK.MenuPress("B") else VT.Close() end
        end
    end)
    -- (setting a gamepad handler switches the frame's input on by itself: off
    -- until it is wanted, else a frame on screen takes the pad from login)
    catcher:EnableGamePadButton(false)
end

function VT.Open()
    if IF.InCombat() then return end
    -- (where: beside the merchant's window, as the game's panels: IF.Focus.Dock)
    VT.sel, VT.column = 1, "items"
    buyFrom = GetTime() + BUY_GAP
    VT.switch:Take()
    panel:Show()
    TakePad(true)
    IF.Focus.DimNative(panel, true)
    VT.Render()
end

function VT.Close()
    panel:Hide()
end

panel:SetScript("OnHide", function()
    TK.CloseMenu()
    TK.DropRemove()
    VT.switch.focus = "ours"
    TakePad(false)
    IF.Focus.DimNative(panel, false)
    if GameTooltip:GetOwner() == panel then GameTooltip:Hide() end
end)

---------------------------------------------------------------------------
-- "Tasks" in the merchant window's legend, Triangle watched
---------------------------------------------------------------------------
local LEGEND_PAD, PROMPT_GAP = 10, 15   -- the game's legend layout (InputLegendPromptGroup.lua)

local function LegendBox()
    local footer = _G.MerchantFrame and _G.MerchantFrame.footer
    local legendFrame = footer and footer.isShown and footer.inputLegend
    local box = legendFrame and legendFrame.promptContainerFrame
    return box and box:IsVisible() and box or nil
end

local prompt
local function Prompt()
    if prompt == nil then
        prompt = false
        local merchant = _G.MerchantFrame
        if not merchant then return nil end
        local holder = K.NewFrame("Frame", nil, merchant)
        local made, p = pcall(function()
            local x = K.NewFrame("Frame", nil, holder, "InputPromptOneIconWithTextTemplate")
            x:SetPromptInputIconKey(1, _G.GAMEPAD_FACE_TOP or KEY)
            x:SetPromptText("Tasks")
            x:EnablePrompt()
            return x
        end)
        if made and p then
            holder.prompt = p
            holder:Hide()
            prompt = holder
        end
    end
    return prompt or nil
end

local function PlacePrompt(holder, box)
    local width = box:GetWidth()
    if holder.box ~= box or not holder.setWidth or math.abs(width - holder.setWidth) > 0.5 then
        holder.box, holder.baseWidth = box, width
        holder.prompt:ClearAllPoints()
        holder.prompt:SetPoint("TOPLEFT", box, "TOPLEFT", width - LEGEND_PAD + PROMPT_GAP, -LEGEND_PAD)
    end
    holder:SetFrameLevel(box:GetFrameLevel() + 2)
    holder.setWidth = holder.baseWidth + PROMPT_GAP + holder.prompt:GetWidth()
    box:SetWidth(holder.setWidth)
end

local function HidePrompt()
    local holder = prompt
    if not holder or not holder:IsShown() then return end
    holder:Hide()
    local box = holder.box
    if box and holder.setWidth and math.abs(box:GetWidth() - holder.setWidth) <= 0.5 then
        box:SetWidth(holder.baseWidth)
    end
    holder.box, holder.setWidth = nil, nil
end

-- With the mouse: a Tasks button of ours under the merchant's window (our
-- own frame, only placed against the game's)
local open = K.NewFrame("Button", "ImprovedForeverVendorTasksButton", UIParent, "UIPanelButtonTemplate")
open:SetSize(100, 24)
open:SetFrameStrata("HIGH")
open:SetText("Tasks")
open:SetScript("OnClick", function() VT.Open() end)
open:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Tasks")
    GameTooltip:AddLine("What your tasks still need that this vendor sells.", 1, 1, 1, true)
    GameTooltip:Show()
end)
open:SetScript("OnLeave", function(self)
    if GameTooltip:GetOwner() == self then GameTooltip:Hide() end
end)
open:Hide()

local wasDown, wanted, checkAt = false, false, 0
local watch = CreateFrame("Frame")
watch:Hide()
watch:SetScript("OnUpdate", function()
    -- (what it sells for the tasks: looked at now and then, not each frame)
    if GetTime() >= checkAt then
        checkAt = GetTime() + 0.5
        wanted = #Wanted(nil) > 0
    end
    local can = wanted and not panel:IsShown() and not IF.InCombat()
    local mouse = can and not IF.Input.Pad() and _G.MerchantFrame and _G.MerchantFrame:IsShown()
    if mouse and not open:IsShown() then
        open:ClearAllPoints()
        open:SetPoint("TOPRIGHT", _G.MerchantFrame, "BOTTOMRIGHT", 0, -4)
        open:Show()
    elseif not mouse and open:IsShown() then
        open:Hide()
    end
    local box = can and LegendBox()
    local holder = box and Prompt()
    if holder then
        PlacePrompt(holder, box)
        holder:Show()
    else
        HidePrompt()
    end
    local down = IsKeyDown and IsKeyDown(KEY) or false
    -- (only while the merchant's window has the pad: its legend up)
    if down and not wasDown and holder then VT.Open() end
    wasDown = down
end)

local events = CreateFrame("Frame")
for _, event in ipairs({ "MERCHANT_SHOW", "MERCHANT_CLOSED", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED" }) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "MERCHANT_SHOW" then
        wasDown, checkAt = IsKeyDown and IsKeyDown(KEY) or false, 0
        watch:Show()
    elseif event == "MERCHANT_CLOSED" then
        watch:Hide()
        open:Hide()
        HidePrompt()
        VT.Close()
    elseif event == "PLAYER_REGEN_DISABLED" then
        VT.Close()
    else
        checkAt = 0
        VT.Render()
    end
end)

TK.OnChange(function()
    if panel:IsShown() then VT.Render() end
end)
TK.OnMenu(function()
    if panel:IsShown() then VT.Render() end
end)

IF.Input.OnChange(function()
    if panel:IsShown() then VT.Render() end
end)
