-- DualSense touchpad clicks. Clicking the pad runs the action of the corner
-- the finger is in (the pad's four quarters): an interface window, a
-- spell, an item or a macro.
--
-- Why a click and not a swipe: on Forever, opening a game window from addon
-- code taints it (its gamepad action bar then trips over a protected call,
-- SetPreferredGamepadInteractTarget, and the game blocks the addon), and
-- Forever passes on only presses from real buttons, so a swipe can't stand
-- in for one. The pad click is a real button (PADBACK): it clicks a secure
-- button whose snippet reads the finger position (GetGamePadState, mapped
-- stick 4) and runs "/click <the game's own button for that window>", as
-- Controller Forever's wheel does. Inside a real press that is a real click,
-- so the window opens untainted, without a prompt, in combat too.
local _, IF = ...

local touch = {}
IF.Touch = touch

-- (/if peek: printed and logged, PeekMap.Say)
local function Say(text)
    if IF.PeekMap and IF.PeekMap.Say then IF.PeekMap.Say(text) end
end

local PAD_STICK = 4       -- StickConfigNameToIndex("Pad") is nil on Forever
local KEY = "PADBACK"     -- what the game calls a touchpad click
local MODIFIERS = { "", "SHIFT-", "CTRL-", "ALT-", "CTRL-SHIFT-", "ALT-SHIFT-", "CTRL-ALT-", "CTRL-ALT-SHIFT-" }

-- Double taps: run by the secure click (below) when a corner has one; none
-- by default now; the Bindings tab records one (RECORD_DOUBLE)
touch.DOUBLE_DEFAULTS = {}

-- A corner's press with L2 held, by default (each only once its action's
-- button is there: the module loaded; "none": the player's choice)
touch.LAYER_DEFAULTS = {
    LT = { upright = "questlog", downleft = "professions", upleft = "talents" },
    RT = { upleft = "diary", upright = "fishcollection", downleft = "wiki" },
}
touch.RECORD_DOUBLE = true

touch.REGIONS = { "upleft", "upright", "downleft", "downright" }
-- Under Steam Input (SteamOS Game Mode) the game's pad has no touchpad
-- finger: set the touchpad there as a four-button pad whose buttons send
-- these keys (numpad, laid out as the corners); each is its corner's press.
-- Bound with a PlayStation pad, or whenever /if cornerkeys is on
touch.CORNER_KEYS = { upleft = "NUMPAD7", upright = "NUMPAD9", downleft = "NUMPAD1", downright = "NUMPAD3" }
-- (with NumLock off, SteamOS Game Mode's default, the same numpad keys reach the game as these)
touch.CORNER_KEYS_NAV = { upleft = "HOME", upright = "PAGEUP", downleft = "END", downright = "PAGEDOWN" }
touch.REGION_LABELS = {
    up = "Top", down = "Bottom", left = "Left", right = "Right", centre = "Centre",
    upleft = "Top left", upright = "Top right", downleft = "Bottom left", downright = "Bottom right",
}

-- (top right: the peek map when the Map module is loaded, else the spellbook)
local DEFAULTS = {
    upleft = "character",
    upright = function() return IF.PeekMap and "peekmap" or "spellbook" end,
    downleft = "character",
    downright = "bags",
}
-- An earlier version had sides and a centre too: their actions move to the
-- corners nearest them, once (top -> top left, right -> top right...)
local FROM_SIDES = { upleft = "up", upright = "right", downleft = "left", downright = "down" }

-- Corners saved for the whole account (IF.db.touch) are copied once to each
-- character logging in, without the spells it hasn't got. What isn't a
-- character's stays the account's: the Steam Input switch (cornerKeys) and
-- the game's touch cursor setting (touchCursor).
function touch.TakeShared()
    local db, char = IF.db, IF.charDB
    if not db.touch then return end
    for _, key in ipairs({ "cornerKeys", "touchCursor" }) do
        if db.touch[key] ~= nil then db[key], db.touch[key] = db.touch[key], nil end
    end
    if char.touch then return end
    char.touch = CopyTable(db.touch)
    local canHave = IF.Override.CanHave()
    local function Clean(corners)
        for region, action in pairs(corners or {}) do
            if not canHave(action) then corners[region] = nil end
        end
    end
    Clean(char.touch.regions)
    Clean(char.touch.doubles)
    for _, corners in pairs(char.touch.layers or {}) do Clean(corners) end
end

function touch.GetSettings()
    local char = IF.charDB
    char.touch = char.touch or {}
    local settings = char.touch
    settings.regions = settings.regions or {}
    if not settings.quarters then
        settings.quarters = true
        local any = false
        for corner in pairs(FROM_SIDES) do
            if settings.regions[corner] and settings.regions[corner] ~= "none" then any = true end
        end
        if not any then
            for corner, side in pairs(FROM_SIDES) do
                local action = settings.regions[side]
                if action and action ~= "none" then settings.regions[corner] = action end
            end
        end
        for _, gone in ipairs({ "up", "down", "left", "right", "centre" }) do
            settings.regions[gone] = nil
        end
    end
    -- (the top left's earlier default, the quest log, now the Character
    -- window's: moved once, when it was never changed)
    if not settings.upleftMoved then
        settings.upleftMoved = true
        if settings.regions.upleft == "questlog" then settings.regions.upleft = "character" end
    end
    for region, action in pairs(DEFAULTS) do
        -- (one that depends on a module: only once every addon has loaded)
        if settings.regions[region] == nil and (type(action) ~= "function" or IsLoggedIn()) then
            settings.regions[region] = type(action) == "function" and action() or action
        end
    end
    -- (a corner's double tap: supported, none made by default for now, nor
    -- recorded in the Bindings tab: touch.RECORD_DOUBLE)
    settings.doubles = settings.doubles or {}
    -- (a corner's press with L2 / R2 held: layers.LT / RT / LTRT[region])
    settings.layers = settings.layers or {}
    -- (the doubles made while it was a test (a single click recorded as a
    -- double, a corner's single stopping for it): given up, once)
    if settings.doublesReset ~= 2 then
        settings.doublesReset = 2
        wipe(settings.doubles)
    end
    -- (the marks of two old default moves, done long ago)
    settings.downleftLTMoved, settings.downleftLTMoved2 = nil, nil
    -- (the removed Recent loot and "nodes" actions: their corners are free again)
    local REMOVED = { recentloot = true, nodes = true }
    for _, corners in pairs({ settings.regions, settings.doubles }) do
        for region, action in pairs(corners) do
            if REMOVED[action] then corners[region] = nil end
        end
    end
    for _, corners in pairs(settings.layers) do
        for region, action in pairs(corners) do
            if REMOVED[action] then corners[region] = nil end
        end
    end
    for layer, corners in pairs(touch.LAYER_DEFAULTS) do
        settings.layers[layer] = settings.layers[layer] or {}
        for region, action in pairs(corners) do
            if IsLoggedIn() and settings.layers[layer][region] == nil and IF.Actions.Macro(action) then
                settings.layers[layer][region] = action
            end
        end
    end
    for region, action in pairs(touch.DOUBLE_DEFAULTS) do
        if IsLoggedIn() and settings.doubles[region] == nil and IF.Actions.Macro(action) then
            settings.doubles[region] = action
        end
    end
    return settings
end

-- A region's action: an interface window or a game action (Actions.lua)
touch.IsBound = IF.Actions.IsBound
touch.GetActions = IF.Actions.Windows
touch.ActionIcon = IF.Actions.Icon
touch.ActionLabel = IF.Actions.Label
touch.Macro = IF.Actions.Macro
touch.InterfaceEntries = IF.Actions.InterfaceEntries

-- The corner a finger position falls in (the secure click's own test).
-- nil: every candidate is off.
function touch.RegionAt(x, y)
    -- The quarter the finger is in; one turned off gives its area to the
    -- corner beside it, then the one above / below it
    local h, v = x > 0 and "right" or "left", y > 0 and "up" or "down"
    local beside = v .. (h == "right" and "left" or "right")
    local across = (v == "up" and "down" or "up") .. h
    for _, name in ipairs({ v .. h, beside, across }) do
        if not touch.IsOff(name) then return name end
    end
end

-- Where the finger is on the pad now, or nil
function touch.FingerPosition()
    if not (C_GamePad and C_GamePad.GetDeviceMappedState) then return nil end
    local state = C_GamePad.GetDeviceMappedState(C_GamePad.GetActiveDeviceID())
    local stick = state and state.sticks and state.sticks[PAD_STICK]
    if stick then return stick.x or 0, stick.y or 0 end
end

-- The corner a key stands for (Steam Input's four keys, CORNER_KEYS), when the keys are in use, else nil
function touch.CornerOfKey(key)
    if not (IF.db and (IF.db.cornerKeys or IF.PadStyle() == "Shapes")) then return nil end
    for region, k in pairs(touch.CORNER_KEYS) do
        if k == key or touch.CORNER_KEYS_NAV[region] == key then return region end
    end
end

-- The touchpad's corners can be bound: a PlayStation pad's own touchpad, or Steam Input's four
-- corner keys (/if cornerkeys, the General tab)
function touch.HasCorners()
    if IF.PadStyle() == "Shapes" then return true end
    return IF.db ~= nil and IF.db.cornerKeys == true
end

-- The game's touchpad click (PADBACK) is the touchpad's: on a PlayStation pad only. Under Steam
-- Input the game sees an Xbox pad: PADBACK is its View button (the Create button there), and the
-- corners come as keys
function touch.ClickIsPad()
    return IF.PadStyle() == "Shapes"
end

-- Where on the pad a corner is, as the finger reports it (x right, y up)
touch.CORNER_SPOT = { upleft = { -0.5, 0.5 }, upright = { 0.5, 0.5 }, downleft = { -0.5, -0.5 }, downright = { 0.5, -0.5 } }

-- A slot turned off: a corner's area becomes its sides', another does
-- nothing when clicked
touch.CORNERS = { upleft = true, upright = true, downleft = true, downright = true }

function touch.IsOff(region)
    local off = touch.GetSettings().off
    return off ~= nil and off[region] == true
end

function touch.ToggleOff(region)
    local settings = touch.GetSettings()
    settings.off = settings.off or {}
    settings.off[region] = not settings.off[region] or nil
    touch.Apply()
    return settings.off[region] == true
end

-- A corner's double tap action (a second tap within a moment of the
-- first), or nil
function touch.DoubleOf(region)
    local action = touch.GetSettings().doubles[region]
    return IF.Actions.IsBound(action) and action or nil
end

function touch.SetDouble(region, key)
    touch.GetSettings().doubles[region] = key or "none"
    touch.Apply()
end

-- A corner's press with L1 ("LB"), R1 ("RB"), L2 ("LT"), R2 ("RT") or
-- several held (in that order: "LBRT"): its action, or nil
local HELD_NAME = { PADLSHOULDER = "LB", PADRSHOULDER = "RB", PADLTRIGGER = "LT", PADRTRIGGER = "RT" }
local ORDER = { "LB", "RB", "LT", "RT" }
touch.LAYERS = {}
for mask = 1, 15 do
    local name = ""
    for i, part in ipairs(ORDER) do
        if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then name = name .. part end
    end
    touch.LAYERS[#touch.LAYERS + 1] = name
end

function touch.LayerAction(region, layer)
    local settings = touch.GetSettings()
    local action = settings.layers[layer] and settings.layers[layer][region]
    return IF.Actions.IsBound(action) and action or nil
end

function touch.SetLayerAction(region, layer, key)
    local settings = touch.GetSettings()
    settings.layers[layer] = settings.layers[layer] or {}
    settings.layers[layer][region] = key or "none"
    touch.Apply()
end

-- The layer of a held list ("PADLSHOULDER", "PADRTRIGGER+PADLTRIGGER"), or
-- nil (nothing held, or a button that makes none)
function touch.LayerOf(held)
    local has = {}
    for key in (held or ""):gmatch("[^%+]+") do
        if not HELD_NAME[key] then return nil end
        has[HELD_NAME[key]] = true
    end
    local name = ""
    for _, part in ipairs(ORDER) do
        if has[part] then name = name .. part end
    end
    return name ~= "" and name or nil
end

function touch.SetAction(region, key)
    touch.GetSettings().regions[region] = key or "none"
    touch.Apply()
end

---------------------------------------------------------------------------
-- The secure click
---------------------------------------------------------------------------

local click = CreateFrame("Button", "ImprovedForeverTouchClick", UIParent,
    "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
click:SetSize(1, 1)
click:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
click:RegisterForClicks("AnyDown", "AnyUp")
click:SetAttribute("ic-stick", PAD_STICK)

-- A double tap: a second tap within DOUBLE seconds of the first. The secure
-- click can't tell time, so a plain frame per corner, shown that long after
-- a tap (from insecure code, fine in combat), tells it
local DOUBLE = 0.35
local windows = {}
for _, region in ipairs(touch.REGIONS) do
    local w = CreateFrame("Frame", nil, UIParent)
    w:Hide()
    w:SetScript("OnUpdate", function(self, elapsed)
        self.left = self.left - elapsed
        if self.left <= 0 then self:Hide() end
    end)
    -- (the click is the game's once it's over, a window being open: Apply)
    w:SetScript("OnHide", function()
        if IF.db and not IF.InCombat() then touch.Apply() end
    end)
    SecureHandlerSetFrameRef(click, "win-" .. region, w)
    windows[region] = w
end

-- A tap's window is open (a second one runs the double tap's action)
function touch.DoubleOpen()
    for _, w in pairs(windows) do
        if w:IsShown() then return true end
    end
    return false
end

-- Acts on the press or the release, whichever ActionButtonUseKeyDown makes
-- action buttons fire on, and only once per click (the pad's left and right
-- halves are two raw buttons that both report as a click). The secure
-- environment has no GetTime or math, so a "held" flag does the debouncing.
SecureHandlerWrapScript(click, "OnClick", click, [[
    self:SetAttribute("type", nil)
    local keydown = (self:GetAttribute("ic-keydown") or 1) == 1
    if down then
        if self:GetAttribute("ic-held") then
            return false
        end
        self:SetAttribute("ic-held", true)
        self:SetAttribute("ic-region", nil)
        self:SetAttribute("useOnKeyDown", nil)
        if not keydown then
            return false
        end
    else
        if not self:GetAttribute("ic-held") then
            return false
        end
        self:SetAttribute("ic-held", nil)
        if keydown then
            -- A corner that is held (the peek map): its release closes the
            -- map it opened (PeekMap.SNIPPET)
            local region = self:GetAttribute("ic-region")
            if not (region and self:GetAttribute("ic-peek-" .. region)) then
                return false
            end
            return self:RunAttribute("ic-peek", false, self:GetAttribute("ic-macro-" .. region))
        end
    end
    local state = GetGamePadState()
    local stick = state and state.sticks and state.sticks[self:GetAttribute("ic-stick")]
    local x, y = stick and stick.x or 0, stick and stick.y or 0
    -- The quarter under the finger; one turned off gives its area to the
    -- corner beside it, then the one above / below it (touch.RegionAt)
    local region
    if button and self:GetAttribute("ic-corner-" .. button) then
        -- (Steam Input: the pad's own touchpad reports no finger; its four
        -- areas come as four keys, each one named for its corner)
        if not self:GetAttribute("ic-off-" .. button) then region = button end
    else
        local h, v = x > 0 and "right" or "left", y > 0 and "up" or "down"
        local order = newtable(v .. h, v .. (h == "right" and "left" or "right"),
            (v == "up" and "down" or "up") .. h)
        for _, name in ipairs(order) do
            if not self:GetAttribute("ic-off-" .. name) then
                region = name
                break
            end
        end
    end
    if not region then
        return false
    end
    self:SetAttribute("ic-region", region)
    self:SetAttribute("ic-twice", nil)
    local macro = self:GetAttribute("ic-macro-" .. region)
    -- L2 / R2 held: the corner's press of that layer, when it has one (as the
    -- crossbar's layers: the game's bars read the triggers themselves)
    local pad = state and state.buttons
    local lb, rb = self:GetAttribute("ic-lb"), self:GetAttribute("ic-rb")
    local lt, rt = self:GetAttribute("ic-lt"), self:GetAttribute("ic-rt")
    if pad then
        local layer = ((lb and pad[lb]) and "LB" or "") .. ((rb and pad[rb]) and "RB" or "")
            .. ((lt and pad[lt]) and "LT" or "") .. ((rt and pad[rt]) and "RT" or "")
        local layered = layer ~= "" and self:GetAttribute("ic-lmacro-" .. layer .. "-" .. region)
        if layered then
            self:SetAttribute("ic-region", nil)
            self:SetAttribute("macrotext", layered)
            self:SetAttribute("type", "macro")
            return
        end
    end
    -- A second tap within a moment of the first: the corner's double
    -- tap's action instead (its window shown by the first, PostClick)
    local again = self:GetAttribute("ic-dmacro-" .. region)
    local window = again and self:GetFrameRef("win-" .. region)
    if window and window:IsShown() then
        self:SetAttribute("ic-twice", true)
        self:SetAttribute("macrotext", again)
        self:SetAttribute("type", "macro")
        return
    end
    if not macro then
        if again then
            return
        end
        return false
    end
    -- (the peek map's press opens it, PeekMap.SNIPPET)
    if self:GetAttribute("ic-peek-" .. region) then
        return self:RunAttribute("ic-peek", true, macro)
    end
    self:SetAttribute("macrotext", macro)
    self:SetAttribute("type", "macro")
]])

click:SetScript("PostClick", function(self, button, down)
    local settings = IF.db and touch.GetSettings()
    -- (the tap that acted: a window for the second one, or the pair done)
    local acts = (self:GetAttribute("ic-keydown") == 1) == (down and true or false)
    local tapped = self:GetAttribute("ic-region")
    if acts and tapped and windows[tapped] and settings and touch.DoubleOf(tapped) then
        local w = windows[tapped]
        if self:GetAttribute("ic-twice") then
            w:Hide()
        else
            w.left = DOUBLE
            w:Show()
        end
    end
    -- (the peek map's corner opened the map: shown as the peek map)
    local region = self:GetAttribute("ic-region")
    if IF.PeekMap and IF.PeekMap.debug then
        Say("peek: pad " .. (down and "down" or "up") .. ", corner " .. tostring(region)
            .. " (" .. tostring(region and settings.regions[region]) .. ", held: "
            .. tostring(region and self:GetAttribute("ic-peek-" .. region)) .. "), ran: "
            .. tostring(self:GetAttribute("type") and self:GetAttribute("macrotext")) .. ", map open: "
            .. tostring(WorldMapFrame and WorldMapFrame:IsShown()))
    end
    if settings and region and settings.regions[region] == "peekmap" and IF.PeekMap then
        IF.PeekMap.Opened(self:GetAttribute("ic-peek-" .. region), self)
    end
    if settings and settings.debug and self:GetAttribute("type") then
        local region = self:GetAttribute("ic-region")
        IF.Print("touch: " .. tostring(touch.REGION_LABELS[region]) .. " -> "
            .. touch.ActionLabel(settings.regions[region]))
    end
end)

---------------------------------------------------------------------------
-- Settings onto the secure button (out of combat only)
---------------------------------------------------------------------------

local pending = false

-- A game window open (bags, Character...): the click is the game's own then
-- (TOGGLEUIFOCUS), moving the pad onto the window and back. Read from the
-- frame manager, never called (Focus.lua)
local function WindowsShown()
    local manager = _G.GamepadMode and GamepadMode.FrameControlsManager
    return manager ~= nil and manager.shownFrames ~= nil and #manager.shownFrames > 0
end

local function GetCVarSafe(name)
    local getter = (C_CVar and C_CVar.GetCVar) or GetCVar
    local ok, value = pcall(getter, name)
    return ok and value or nil
end

-- (setting a CVar fires CVAR_UPDATE at once, which applies again: that is ours, ignored)
local settingCVar = false
local function SetCVarSafe(name, value)
    local setter = (C_CVar and C_CVar.SetCVar) or SetCVar
    settingCVar = true
    pcall(setter, name, value)
    settingCVar = false
end

-- A finger sliding on the pad moves the mouse cursor (the game's touch
-- cursor) and shows it, which a click on a corner starts with: off while
-- the click is ours, the player's own setting back when it isn't (kept in
-- the settings in case the game closes before it's given back)
local CURSOR_CVAR = "GamePadTouchCursorEnable"

local function BlockTouchCursor(block)
    local db = IF.db
    local current = GetCVarSafe(CURSOR_CVAR)
    if current == nil then return end
    if block then
        if current ~= "0" then
            db.touchCursor = current
            SetCVarSafe(CURSOR_CVAR, "0")
        end
    elseif db.touchCursor ~= nil then
        local saved = db.touchCursor
        db.touchCursor = nil
        if current ~= saved then SetCVarSafe(CURSOR_CVAR, saved) end
    end
end

-- The game's gamepad cursor drawn: the pad is on a panel of the game's (read, never touched)
-- (the pointer alone isn't it: Forever leaves it shown in the world too; the frame manager says
-- whether the pad is on the game's interface)
function touch.CursorUp()
    local manager = _G.GamepadMode and GamepadMode.FrameControlsManager
    if manager and manager.isUIFocused == false then return false end
    local nav = _G.SmartNavigation
    local pointer = nav and nav.Pointer
    if not pointer then return false end
    local ok, shown = pcall(function() return pointer:IsShown() and pointer:GetAlpha() > 0 end)
    return ok and shown and true or false
end

local focusOwner = CreateFrame("Frame")

function touch.Apply()
    if IF.InCombat() then
        pending = true
        return
    end
    pending = false
    local settings = touch.GetSettings()
    click:SetAttribute("ic-keydown", GetCVarSafe("ActionButtonUseKeyDown") == "0" and 0 or 1)
    local function PadIndex(button)
        local index = C_GamePad and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(button)
        return index and index + 1 or nil
    end
    click:SetAttribute("ic-lb", PadIndex("PADLSHOULDER"))
    click:SetAttribute("ic-rb", PadIndex("PADRSHOULDER"))
    click:SetAttribute("ic-lt", PadIndex("PADLTRIGGER"))
    click:SetAttribute("ic-rt", PadIndex("PADRTRIGGER"))
    local keydown = click:GetAttribute("ic-keydown") == 1
    for _, region in ipairs(touch.REGIONS) do
        local off = touch.IsOff(region)
        local action = settings.regions[region]
        click:SetAttribute("ic-corner-" .. region, true)
        -- The peek map: open while the pad is held (where actions run on
        -- the press; else each click opens / closes it)
        -- (a corner with a double tap keeps its single one: a secure press can't
        -- be held back to see whether a second follows; as the fishing pole's
        -- R2, the second tap first undoes the first's)
        local double = touch.DoubleOf(region)
        local peek = action == "peekmap" and keydown and not off and not double
        click:SetAttribute("ic-off-" .. region, off or nil)
        click:SetAttribute("ic-macro-" .. region, not off and touch.Macro(action) or nil)
        click:SetAttribute("ic-peek-" .. region, peek or nil)
        for _, layer in ipairs(touch.LAYERS) do
            local held = touch.LayerAction(region, layer)
            click:SetAttribute("ic-lmacro-" .. layer .. "-" .. region, not off and held and touch.Macro(held) or nil)
        end
        -- (its double tap's action, after what undoes the first tap's: a window
        -- toggled again, a cast stopped (Fishing.lua's lure does the same))
        local dmacro = not off and double and touch.Macro(double) or nil
        if dmacro then
            local single = touch.Macro(action)
            if single and IF.Actions.IsWindow(action) and action ~= "peekmap" then
                dmacro = single .. "\n" .. dmacro
            elseif type(action) == "string" and action:match("^spell:") then
                dmacro = "/stopcasting\n" .. dmacro
            end
        end
        click:SetAttribute("ic-dmacro-" .. region, dmacro)
    end
    if IF.PeekMap then IF.PeekMap.Arm(click) end
    ClearOverrideBindings(click)
    -- While the panel is open it owns the touchpad click (it picks the slot
    -- under the finger); it gives it back when it closes (BindEditor.lua).
    -- Only a PlayStation pad has a touchpad: on others the same button is
    -- View / Minus, left to the game.
    local panelOpen = IF.Menu and IF.Menu.IsOpen and IF.Menu.IsOpen()
    -- (and only while the game has the gamepad's focus, Binds.lua, with no
    -- window of its open for its own click to focus; through combat whatever
    -- is open, as the other world bindings. Or the peek map has it: the
    -- pad's release closes it)
    -- (and not while the game's own cursor is up on a panel of its that isn't a window, the
    -- native party panel: its click is the game's then. Not in combat: it stays ours there)
    local free = (not WindowsShown() and not touch.CursorUp()) or UnitAffectingCombat("player") or touch.DoubleOpen()
    local inGame = (IF.Binds.InGame() and free) or (IF.PeekMap and IF.PeekMap.IsPeeking())
    local shapes = IF.PadStyle() == "Shapes"
    local ours = settings.enabled ~= false and shapes and IF.Binds.PadOverrides()
    local keys = settings.enabled ~= false and (shapes or IF.db.cornerKeys) and IF.Binds.PadOverrides()
    if keys and not panelOpen and inGame then
        for region, key in pairs(touch.CORNER_KEYS) do
            SetOverrideBindingClick(click, true, key, click:GetName(), region)
            SetOverrideBindingClick(click, true, touch.CORNER_KEYS_NAV[region], click:GetName(), region)
        end
    end
    if ours and not panelOpen and inGame then
        for _, modifier in ipairs(MODIFIERS) do
            SetOverrideBindingClick(click, true, modifier .. KEY, click:GetName(), "LeftButton")
        end
    end
    -- (another button for the game's own touchpad click, the Bindings tab's "Focus panels": the
    -- same game command on it, so its press is the game's, untainted: the way to the native party
    -- panel while the touchpad is ours)
    ClearOverrideBindings(focusOwner)
    local focusSpec = IF.db and IF.db.focusKey
    local focusKey = focusSpec and IF.Binds.KeyOf(focusSpec)
    if focusKey and not panelOpen and IF.Binds.InGame() and IF.Binds.PadOverrides() then
        local ok, command = pcall(GetBindingAction, KEY, false)
        SetOverrideBinding(focusOwner, true, focusKey, ok and command and command ~= "" and command or "TOGGLEUIFOCUS")
    end
    if IF.PeekMap and IF.PeekMap.debug then
        Say("touch: apply, bound: " .. tostring(ours and not panelOpen and inGame) .. ", in game: "
            .. tostring(IF.Binds.InGame()) .. ", windows: " .. tostring(WindowsShown()) .. ", peeking: "
            .. tostring(IF.PeekMap.IsPeeking()) .. ", panel open: " .. tostring(panelOpen))
    end
    -- (the panel picks the corner under the finger too)
    BlockTouchCursor(ours and (inGame or panelOpen) and true or false)
end

-- /if peek: why the click is or isn't ours, each part of touch.Apply's test
function touch.Probe()
    local settings = touch.GetSettings()
    local manager = _G.GamepadMode and GamepadMode.FrameControlsManager
    local names = {}
    for _, frame in ipairs(manager and manager.shownFrames or {}) do
        names[#names + 1] = type(frame) == "table" and frame.GetName and (frame:GetName() or "?") or tostring(frame)
    end
    Say("touch: PADBACK -> " .. tostring(GetBindingAction(KEY, true)) .. ", enabled: "
        .. tostring(settings.enabled ~= false) .. ", pad: " .. tostring(IF.PadStyle()) .. ", panel open: "
        .. tostring(IF.Menu and IF.Menu.IsOpen and IF.Menu.IsOpen()) .. ", in game: " .. tostring(IF.Binds.InGame())
        .. ", windows: " .. (#names > 0 and table.concat(names, " ") or "none") .. ", pending: " .. tostring(pending))
    local x, y = touch.FingerPosition()
    Say("touch: finger " .. tostring(x) .. ", " .. tostring(y) .. ", keydown: "
        .. tostring(click:GetAttribute("ic-keydown")) .. ", top right: " .. tostring(click:GetAttribute("ic-macro-upright"))
        .. ", held: " .. tostring(click:GetAttribute("ic-peek-upright")) .. ", cursor: " .. tostring(GetCVarSafe(CURSOR_CVAR)))
end

function touch.CycleAction(region, step)
    local settings = touch.GetSettings()
    local list = touch.GetActions()
    local current = 1
    for index, key in ipairs(list) do
        if key == settings.regions[region] then
            current = index
        end
    end
    settings.regions[region] = list[(current - 1 + step) % #list + 1]
    touch.Apply()
end


-- An earlier version turned the touchpad edges into paddle buttons with a
-- gamepad config; Forever ignores those presses, so take it out again.
local function RemoveOldConfig(settings)
    if settings.configInstalled and C_GamePad and C_GamePad.DeleteConfig then
        C_GamePad.DeleteConfig({ vendorID = 1356, productID = 3302 })
        C_GamePad.ApplyConfigs()
    end
    settings.configInstalled, settings.actions, settings.reach, settings.buttons = nil, nil, nil, nil
end

IF.OnLogin(function()
    RemoveOldConfig(touch.GetSettings())
    touch.Apply()
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("CVAR_UPDATE")
events:RegisterEvent("PLAYER_LOGOUT")
events:SetScript("OnEvent", function(_, event, cvar)
    if not IF.db or settingCVar or (event == "CVAR_UPDATE" and cvar == "GamePadTouchCursorEnable") then
        return
    end
    -- (the touch cursor saved as the player had it; blocked again at login)
    if event == "PLAYER_LOGOUT" then
        return BlockTouchCursor(false)
    end
    if pending or (event == "CVAR_UPDATE" and IF.KeysCVar(cvar)) then
        touch.Apply()
    end
end)

-- A game window opened or closed: the click is ours or the game's again
local lastShown, wait = nil, 0
events:SetScript("OnUpdate", function(_, elapsed)
    wait = wait - elapsed
    if wait > 0 or not IF.db then return end
    wait = 0.1
    local now = WindowsShown()
    if now ~= lastShown then
        lastShown = now
        local took = IF.Run("touchpad: windows changed", touch.Apply)
        if took then IF.Note(("touchpad, windows shown %s: %.2f ms"):format(tostring(now), took)) end
    end
end)

-- Another controller in hand: the touchpad click only on a PlayStation pad
IF.OnPadStyleChanged(function() touch.Apply() end)

-- Its binding, on the Bindings tab (Binds.lua)
local B = IF.Binds
B.Add({
    id = "touch", label = "Touchpad corners", group = "Other", tab = "bindings",
    icon = "gamepad-ps-touchpad-normal", context = "world", order = 32,
    tip = "Clicking the touchpad runs what its corner holds (set on its corners here). PlayStation controllers only:"
        .. " the touchpad's corners are not a button, so no other press can take one.",
    accepts = function(spec) return spec == "PADBACK" and IF.PadStyle() == "Shapes" end,
    refuse = "The touchpad corners go on the PlayStation touchpad click only",
    specs = function()
        local on = IF.Touch.GetSettings().enabled ~= false and IF.PadStyle() == "Shapes"
        return on and { "PADBACK" } or {}
    end,
    set = function(spec)
        IF.Touch.GetSettings().enabled = spec ~= nil
        IF.Touch.Apply()
    end,
})

-- A button of the player's own for the game's touchpad click (focus on the game's panels, the
-- native party panel): the touchpad is ours while the game has the focus, so this one is the game's
B.Add({
    id = "focuspanels", label = "Focus panels", group = "Other", tab = "bindings",
    icon = "gamepad-ps-touchpad-normal", context = "world", order = 33,
    tip = "Does what the game's own touchpad click does: puts the pad on its panels, the party panel on the left "
        .. "among them. For when the touchpad click is taken by the corners.",
    accepts = function(spec) return B.Overridable(spec) end,
    refuse = function(spec)
        local _, _, double = B.Parse(spec)
        return double and "Focus panels: a single press, not pressed twice" or nil
    end,
    specs = function() return IF.db.focusKey and B.One(IF.db.focusKey) or {} end,
    set = function(spec)
        IF.db.focusKey = spec
        IF.Touch.Apply()
    end,
    reset = function()
        IF.db.focusKey = nil
        IF.Touch.Apply()
    end,
})

-- /if cornerkeys log: for LOG_FOR seconds, each key the game gets (not the pad's own buttons) in
-- the chat: the corner it stands for, what it is bound to now, and why the corners are or aren't
-- bound (in game, a window open, the game's cursor up); each corner click that runs, too
local LOG_FOR = 30
local logger, logUntil
local function Str(value)
    local ok, text = pcall(tostring, value)
    return ok and text or "<hidden>"
end
local function LogState(prefix)
    local parts = {}
    for _, region in ipairs(touch.REGIONS) do
        local key, nav = touch.CORNER_KEYS[region], touch.CORNER_KEYS_NAV[region]
        local bound, navBound = GetBindingAction(key, true), GetBindingAction(nav, true)
        parts[#parts + 1] = key:gsub("NUMPAD", "N") .. "=" .. (bound ~= "" and bound:gsub("^CLICK ImprovedForeverTouchClick", "ours") or "-")
            .. " " .. nav .. "=" .. (navBound ~= "" and navBound:gsub("^CLICK ImprovedForeverTouchClick", "ours") or "-")
            .. "/" .. (click:GetAttribute("ic-macro-" .. region) and "macro" or "no macro")
    end
    IF.Print(prefix .. " pad " .. Str(IF.PadStyle()) .. ", cornerkeys " .. Str(IF.db.cornerKeys)
        .. ", in game " .. Str(IF.Binds.InGame()) .. ", windows " .. Str(WindowsShown()) .. ", cursor "
        .. Str(touch.CursorUp()) .. ", ui focus " .. Str(_G.GamepadMode and GamepadMode.FrameControlsManager
            and GamepadMode.FrameControlsManager.isUIFocused) .. ", overrides " .. Str(IF.Binds.PadOverrides()))
    IF.Print("  " .. table.concat(parts, "  "))
end
function touch.StartKeyLog()
    if IF.InCombat() then return IF.Print("Not in combat.") end
    if not logger then
        logger = CreateFrame("Frame")
        logger:SetScript("OnKeyDown", function(_, key)
            if key:find("^PAD") and key ~= "PADBACK" then return end
            local region = touch.CornerOfKey(key)
            IF.Print("key " .. Str(key) .. (region and (" = " .. touch.REGION_LABELS[region]) or "")
                .. ", bound to " .. Str(GetBindingAction(key, true) ~= "" and GetBindingAction(key, true) or "nothing"))
        end)
        logger:SetScript("OnUpdate", function(self)
            if GetTime() < logUntil then return end
            if not IF.InCombat() then self:EnableKeyboard(false) end
            self:Hide()
            touch.logging = nil
            LogState("cornerkeys log: over.")
        end)
    end
    logUntil = GetTime() + LOG_FOR
    touch.logging = true
    logger:Show()
    logger:EnableKeyboard(true)
    logger:SetPropagateKeyboardInput(true)
    LogState("cornerkeys log: " .. LOG_FOR .. " s, press the touchpad's corners.")
end
click:HookScript("PostClick", function(self, button, down)
    if touch.logging and self:GetAttribute("type") then
        IF.Print("click " .. Str(button) .. (down and " down" or " up") .. ": " .. Str(self:GetAttribute("ic-region"))
            .. " runs " .. Str(self:GetAttribute("macrotext")))
    end
end)

-- /if cornerkeys on|off: the four corner keys (numpad 7 9 1 3, from Steam Input's touchpad areas)
-- bound even when the pad isn't seen as a PlayStation one (SteamOS Game Mode)
IF.AddCommand("cornerkeys", function(words)
    local word = words[1]
    if word == "log" then return touch.StartKeyLog() end
    if word == "on" or word == "off" then
        IF.db.cornerKeys = word == "on" or nil
        touch.Apply()
        if IF.Menu and IF.Menu.IsOpen and IF.Menu.IsOpen() then IF.Menu.Render() end
    end
    IF.Print("cornerkeys: " .. (IF.db.cornerKeys and "on" or "off")
        .. " (numpad 7 9 1 3 = top left, top right, bottom left, bottom right)")
end, "on|off|log: touchpad corners from four numpad keys (Steam Input); log: 30 s of keys in the chat")

-- The cursor coming or going: the click is the game's or ours again
local cursorWatch, cursorWas = CreateFrame("Frame"), false
cursorWatch:SetScript("OnUpdate", function(self, elapsed)
    self.t = (self.t or 0) + elapsed
    if self.t < 0.15 then return end
    self.t = 0
    local now = touch.CursorUp()
    if now ~= cursorWas then
        cursorWas = now
        if not IF.InCombat() and IF.db then touch.Apply() end
    end
end)
