-- Button overrides: a press of the controller (a spec, Binds.lua: a button,
-- a button pressed twice, or one pressed while a button the game turns into
-- Shift / Ctrl / Alt is held) runs a spell, an item, a macro, an emote or
-- opens a window instead of its own game action. Each is an override
-- binding to a secure button running a macro, so it works in combat (it can
-- only change out of it). Set in the Bindings tab (BindEditor.lua);
-- IF.charDB.overrides = { [spec] = action }, the character's own, actions as
-- the touchpad's (Touchpad.lua). Not on R3 (the wheels') nor a PlayStation
-- touchpad (its corners').
local _, IF = ...

local O = {}
IF.Override = O

function O.Settings()
    -- (the bind probe's log, the probe gone)
    IF.db.bindLog = nil
    local char = IF.charDB
    char.overrides = char.overrides or {}
    -- A press the game keeps (Binds.GameOwns; set before it was refused):
    -- never runs, let go
    for spec in pairs(char.overrides) do
        local _, _, double = IF.Binds.Parse(spec)
        if not double and IF.Binds.GameOwns(spec) then char.overrides[spec] = nil end
    end
    return char.overrides
end

-- A test for saved actions: false for a spell this character hasn't got in the
-- spellbook (by name: any rank), true for everything else.
function O.CanHave()
    local known = {}
    for _, spell in ipairs(IF.GetSpellbookSpells()) do known[spell.name] = true end
    return function(action)
        local id = tonumber(action:match("^spell:(%d+)"))
        return not id or known[IF.SpellInfo(id) or ""] == true
    end
end

-- Presses and keys saved for the whole account (IF.db) go to one character:
-- a spell to the first one logging in that has it in the spellbook, everything
-- else to the first one logging in. A press the character has set itself stays.
function O.TakeShared()
    local db, char = IF.db, IF.charDB
    char.keyBinds = char.keyBinds or db.keyBinds
    db.keyBinds = nil
    if not (db.overrides or db.keyActions) then return end
    local canHave = O.CanHave()
    for _, name in ipairs({ "overrides", "keyActions" }) do
        local shared = db[name] or {}
        local own = char[name] or {}
        char[name] = own
        for press, action in pairs(shared) do
            if canHave(action) then
                if own[press] == nil then own[press] = action end
                shared[press] = nil
            end
        end
        if not next(shared) then db[name] = nil end
    end
end

function O.Get(button)
    return O.Settings()[button]
end

-- An action's name and icon (nil: none)
function O.ActionLabel(action)
    if not IF.Actions.IsBound(action) then return nil end
    local emote = action:match("^emote:(.+)$")
    if emote then return (IF.ActionInfo(action)) or emote end
    return IF.Actions.Label(action)
end

function O.ActionIcon(action)
    if not IF.Actions.IsBound(action) then return nil end
    return IF.Actions.Icon(action) or select(2, IF.ActionInfo(action)) or 134400
end

-- What the button's secure click runs, or nil
function O.Macro(action)
    if type(action) ~= "string" or action == "none" then return nil end
    local emote = action:match("^emote:(.+)$")
    if emote then return "/" .. emote end
    return IF.Actions.Macro(action)
end

-- The key a press is bound on, or nil when an action can't go on it
function O.BindingKey(spec)
    return IF.Binds.KeyOf(spec)
end

function O.Supports(spec)
    local _, _, double = IF.Binds.Parse(spec)
    if double then return O.BindingKey(spec) ~= nil or IF.Binds.DoubleKey(spec) ~= nil end
    return O.BindingKey(spec) ~= nil
end

-- A double press set, its single press not ours: watched (below), so out
-- of combat only
function O.NeedsSingle(spec)
    local held, pressed, double = IF.Binds.Parse(spec)
    return double and O.Get(spec) ~= nil and O.Get(IF.Binds.Spec(held, pressed)) == nil
end
O.OutOfCombatOnly = O.NeedsSingle

-- Why action can't go on spec, or nil: Autorun is the game's binding,
-- so only on a press with a key of its own; a press held as the peek map
-- (PeekMap.lua's hold button, not ours) leaves its press twice nothing to
-- run with
function O.Refusal(spec, action)
    local B = IF.Binds
    local held, pressed, double = B.Parse(spec)
    if action == "autorun" and (double or not B.KeyOf(spec)) then
        return "Autorun goes only on a press of its own: not pressed twice, a crossbar slot or a wheel"
    end
    if not IF.PeekMap then return nil end
    local single = B.Spec(held, pressed)
    if not B.KeyOf(single) then return nil end
    local twice = B.Spec(held, pressed, true)
    if double and action ~= "peekmap" and O.Get(single) == "peekmap" then
        return B.Text(single) .. " holds the peek map: pressed twice it can't run anything"
    end
    if not double and action == "peekmap" and O.Get(twice) and O.Get(twice) ~= "peekmap" then
        return B.Text(twice) .. " has " .. (O.ActionLabel(O.Get(twice)) or "an action")
            .. ": with the peek map on " .. B.Text(single) .. " it can't run"
    end
end

local owner = CreateFrame("Frame", "ImprovedForeverOverrides")
local nothing = CreateFrame("Button", "ImprovedForeverNothing", UIParent)

-- The game's autorun still on L3 alone: no Autorun action set, and nothing
-- of ours on L3
function O.AutorunOnL3()
    for _, action in pairs(O.Settings()) do
        if action == "autorun" then return false end
    end
    return O.Get("PADLSTICK") == nil and #IF.Binds.Bound("PADLSTICK") == 0
end
local buttons = {}
local pending = false

-- A double click: a second click within DOUBLE seconds of the first. The
-- secure click can't tell time, so a plain frame shown for that long
-- after each click (from insecure code, fine in combat) tells it
local DOUBLE = 0.35

-- A pad button's place in GetGamePadState().buttons
local function PadIndex(button)
    local index = C_GamePad and C_GamePad.ButtonBindingToIndex and C_GamePad.ButtonBindingToIndex(button)
    return index and index + 1 or nil
end

local function SecureButton(key)
    local b = buttons[key]
    if b then return b end
    b = CreateFrame("Button", "ImprovedForeverOverride" .. key:gsub("%-", "_"), UIParent,
        "SecureActionButtonTemplate,SecureHandlerBaseTemplate")
    b:SetSize(1, 1)
    b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
    b:SetAttribute("type", "macro")
    -- (both edges, as every press of ours that works: a binding's click
    -- reaches a button registered for one only not at all; the one it acts
    -- on is ic-down's)
    b:RegisterForClicks("AnyDown", "AnyUp")
    local window = CreateFrame("Frame", nil, UIParent)
    window:Hide()
    window:SetScript("OnUpdate", function(self, elapsed)
        self.left = self.left - elapsed
        if self.left <= 0 then self:Hide() end
    end)
    SecureHandlerSetFrameRef(b, "window", window)
    -- The second click of a pair runs the double click's action (if it has
    -- one), any other the single click's
    SecureHandlerWrapScript(b, "OnClick", b, [[
        if not down ~= not self:GetAttribute("ic-down") then return false end
        -- A trigger held (L2 / R2; R2 is no modifier, the key comes the
        -- same with it): the press is the game's crossbar button of that
        -- layer, ic-layer-<LT | RT | LTRT> (the game's bars read the triggers
        -- themselves)
        local state = GetGamePadState()
        local pad = state and state.buttons
        local lt, rt = self:GetAttribute("ic-lt"), self:GetAttribute("ic-rt")
        if pad and (lt or rt) then
            local layer = ((lt and pad[lt]) and "LT" or "") .. ((rt and pad[rt]) and "RT" or "")
            local held = layer ~= "" and self:GetAttribute("ic-layer-" .. layer)
            if held then
                -- the macro of the page shown: the game's button holds its action slot as its ID
                local ref = self:GetFrameRef("layer-" .. layer)
                local id = ref and ref:GetID()
                held = id and self:GetAttribute("ic-macro-" .. layer .. "-" .. id) or held
                self:SetAttribute("macrotext", held)
                return
            end
        end
        local window = self:GetFrameRef("window")
        local double = self:GetAttribute("ic-double")
        if double and window and window:IsShown() then
            self:SetAttribute("macrotext", double)
        else
            self:SetAttribute("macrotext", self:GetAttribute("ic-single"))
        end
        if not self:GetAttribute("macrotext") then return false end
    ]])
    -- After each click: the window opens, or a pair just ended it
    b:HookScript("OnClick", function(self, _, down)
        if not down ~= not self:GetAttribute("ic-down") then return end
        if window:IsShown() then
            window:Hide()
        else
            window.left = DOUBLE
            window:Show()
        end
    end)
    buttons[key] = b
    return b
end

function O.Apply()
    if IF.InCombat() then
        pending = true
        return
    end
    pending = false
    -- (the peek map's presses: its hold button's, PeekMap.lua)
    local peek = IF.PeekMap ~= nil
    if peek then IF.PeekMap.Apply() end
    ClearOverrideBindings(owner)
    if IF.WandShoot then IF.WandShoot.Bind(nil) end
    -- Only while the game has the gamepad's focus (Binds.lua), and the switch is on
    if not IF.Binds.PadOverrides() then wipe(O.watched) end
    if not IF.Binds.InGame() or not IF.Binds.PadOverrides() then return end
    -- Fires on the press or the release, as the game's action buttons do
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local onDown = get and get("ActionButtonUseKeyDown") ~= "0"
    -- Per key bound: its single and double press's macros
    local macros, peekKeys, autorunKeys = {}, {}, {}
    for spec, action in pairs(O.Settings()) do
        local key, macro = O.BindingKey(spec), O.Macro(action)
        local _, _, double = IF.Binds.Parse(spec)
        if key and peek and action == "peekmap" and not double then
            peekKeys[key] = true
        elseif key and action == "autorun" and not double then
            autorunKeys[key] = true
        elseif key and macro then
            macros[key] = macros[key] or {}
            macros[key][double and "double" or "single"] = macro
        end
    end
    -- A double press without a single one of ours: watched (below)
    wipe(O.watched)
    for spec, action in pairs(O.Settings()) do
        local key, macro = IF.Binds.DoubleKey(spec), O.Macro(action)
        if key and macro and O.NeedsSingle(spec) then
            local held, pressed = IF.Binds.Parse(spec)
            O.watched[#O.watched + 1] = { key = key, held = held, pressed = pressed, macro = macro, onDown = onDown }
        end
    end
    for key, m in pairs(macros) do
        -- Only with its own click's action: a double click alone would leave
        -- the single click doing nothing (the game's own action, autorun on
        -- L3, can't be run from here), so it is watched instead
        if m.single then
            local b = SecureButton(key)
            b:SetAttribute("ic-down", onDown)
            -- (the template acts on the edge this says, as Easy Controller's)
            b:SetAttribute("useOnKeyDown", onDown)
            b:SetAttribute("ic-single", m.single)
            b:SetAttribute("ic-double", m.double)
            b:SetAttribute("ic-lt", nil)
            b:SetAttribute("ic-rt", nil)
            -- (with priority, as the wheels' and the bags' presses: the
            -- game's own gamepad bindings, its Main Menu wheel on Options,
            -- would win over a plain override)
            SetOverrideBindingClick(owner, true, key, b:GetName(), "LeftButton")
        end
    end
    -- Autorun moved: the game's binding on its press; L3, its own press,
    -- given a button that does nothing when nothing else is on it, so L3
    -- held with a shoulder no longer runs the game's autorun too
    for key in pairs(autorunKeys) do SetOverrideBinding(owner, true, key, "TOGGLEAUTORUN") end
    if next(autorunKeys) and not O.Get("PADLSTICK") and #IF.Binds.Bound("PADLSTICK") == 0 then
        SetOverrideBindingClick(owner, true, "PADLSTICK", nothing:GetName())
    end
    -- Square with a wand: shoot instead of the melee swing (WandShoot.lua),
    -- bound only while an enemy is targeted, unless the player set an
    -- action of their own on it
    local wand, layers
    if IF.WandShoot then wand, layers = IF.WandShoot.Macro() end
    local square = O.BindingKey("PAD3")
    if wand and square and not macros[square] and not peekKeys[square] then
        local b = SecureButton(square)
        b:SetAttribute("ic-down", onDown)
        b:SetAttribute("useOnKeyDown", onDown)
        b:SetAttribute("ic-single", wand)
        b:SetAttribute("ic-double", nil)
        b:SetAttribute("ic-lt", PadIndex("PADLTRIGGER"))
        b:SetAttribute("ic-rt", PadIndex("PADRTRIGGER"))
        for _, layer in ipairs({ "LT", "RT", "LTRT" }) do
            local l = layers[layer]
            b:SetAttribute("ic-layer-" .. layer, l and l.click)
            if l then
                SecureHandlerSetFrameRef(b, "layer-" .. layer, l.button)
                for slot, body in pairs(l.macros) do
                    -- (no macro: nil, so an old text never stays)
                    b:SetAttribute("ic-macro-" .. layer .. "-" .. slot, body or nil)
                end
            end
        end
        IF.WandShoot.Bind(square, b:GetName())
    end
end

-- Actions on keyboard keys (the Bindings tab's keyboard / mouse press of
-- a spell, item...): IF.charDB.keyActions = { [key] = action }, "ALT-F". Each
-- an override binding to the same kind of secure button, whatever has the
-- focus, out of combat (kept through it).
local keyOwner = CreateFrame("Frame", "ImprovedForeverKeyActions")

function O.KeySettings()
    IF.charDB.keyActions = IF.charDB.keyActions or {}
    return IF.charDB.keyActions
end

function O.KeyAction(key)
    return IF.charDB and O.KeySettings()[key] or nil
end

function O.ApplyKeys()
    if IF.InCombat() then
        pending = true
        return
    end
    ClearOverrideBindings(keyOwner)
    local peek = IF.PeekMap ~= nil
    if peek then IF.PeekMap.Apply() end
    local get = C_CVar and C_CVar.GetCVar or GetCVar
    local onDown = get and get("ActionButtonUseKeyDown") ~= "0"
    for key, action in pairs(O.KeySettings()) do
        local macro = not (peek and action == "peekmap") and O.Macro(action)
        if macro then
            local b = SecureButton(key)
            b:SetAttribute("ic-down", onDown)
            b:SetAttribute("useOnKeyDown", onDown)
            b:SetAttribute("ic-single", macro)
            b:SetAttribute("ic-double", nil)
            SetOverrideBindingClick(keyOwner, false, key, b:GetName(), "LeftButton")
        elseif action == "autorun" then
            SetOverrideBinding(keyOwner, false, key, "TOGGLEAUTORUN")
        end
    end
end

-- An action on a key (nil / "none": off it), the key taken from any binding
-- of ours on it
function O.SetKey(key, action)
    if not key then return end
    action = (action and action ~= "none") and action or nil
    if action then
        for _, def in ipairs(IF.Binds.KeyBound(key)) do IF.Binds.SetKey(def.id, nil) end
    end
    O.KeySettings()[key] = action
    O.ApplyKeys()
end

-- An action for a button (nil / "none": back to the game's own)
function O.Set(button, action)
    O.Settings()[button] = (action and action ~= "none") and action or nil
    O.Apply()
end

-- A binding that went away (id) leaves its presses to an action: its pad press (spec) and its
-- keyboard key (IF.charDB.keyBinds[id]) go on as the action where the press is free for one (none
-- yet; a press the core takes, B.KeyOf; a key, not a click). The caller clears spec; the key is
-- cleared here. Applied now: the login may have run the bindings already.
function O.Adopt(id, spec, action)
    local B, keys = IF.Binds, IF.charDB.keyBinds
    local key = keys and keys[id]
    if spec and B.KeyOf(spec) and O.Settings()[spec] == nil then O.Settings()[spec] = action end
    if type(key) == "string" and not B.IsClick(key) and O.KeySettings()[key] == nil then
        O.KeySettings()[key] = action
    end
    if keys then keys[id] = nil end
    O.Apply()
    O.ApplyKeys()
end

---------------------------------------------------------------------------
-- Double presses whose single press stays the game's (L3's Auto Run, a
-- crossbar slot...): the game's binding can't be shared, so the button is
-- watched. When its first press is let go, the button is bound to a button
-- of ours for DOUBLE seconds: a second press then runs the double's action,
-- and the button goes back to the game. Bindings can't change in combat:
-- there the button is just the game's. (Armed on the release, not the
-- press: the game's binding gets its release, L2 / R2's crossbar paging
-- needs it.)
---------------------------------------------------------------------------
O.watched = {}
local watchOwner = CreateFrame("Frame", "ImprovedForeverDoubleWatch")
local twice = CreateFrame("Button", "ImprovedForeverDoubleAction", UIParent, "SecureActionButtonTemplate")
twice:SetAttribute("type", "macro")
local armed -- { w (the watched press), ends, fired }

-- The binding first, its record after: in combat the binding can't go, so
-- the record stays (the press still armed, as it is in game) and it goes
-- once combat ends
local function Disarm()
    if IF.InCombat() then return end
    ClearOverrideBindings(watchOwner)
    armed = nil
end

local function Arm(w)
    if IF.InCombat() then return end
    twice:RegisterForClicks(w.onDown and "AnyDown" or "AnyUp")
    twice:SetAttribute("useOnKeyDown", w.onDown)
    twice:SetAttribute("macrotext", w.macro)
    SetOverrideBindingClick(watchOwner, true, w.key, twice:GetName(), "LeftButton")
    armed = { w = w, ends = GetTime() + DOUBLE }
end

twice:HookScript("OnClick", function()
    if armed then armed.fired = true end
end)

watchOwner:SetScript("OnUpdate", function()
    if not IsKeyDown then return end
    if armed then
        if IF.InCombat() then return end
        local w = armed.w
        local down = IsKeyDown(w.pressed)
        -- Over: done (once let go), timed out, or the held one let go
        if (armed.fired and not down) or (not armed.fired and GetTime() >= armed.ends)
            or (w.held and not IsKeyDown(w.held)) then
            Disarm()
        end
        return
    end
    if #O.watched == 0 or IF.InCombat() or not IF.Binds.InGame() or not IF.Binds.PadOverrides()
        or (IF.Menu and IF.Menu.IsOpen()) then
        return
    end
    for _, w in ipairs(O.watched) do
        local down = IsKeyDown(w.pressed) and (not w.held or IsKeyDown(w.held))
        -- The first press let go: the second one is ours for a moment
        if w.wasDown and not IsKeyDown(w.pressed) and (not w.held or IsKeyDown(w.held)) then Arm(w) end
        w.wasDown = down
        if armed then break end
    end
end)

watchOwner:RegisterEvent("PLAYER_REGEN_DISABLED")
watchOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
watchOwner:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" or armed then Disarm() end
end)

IF.OnLogin(O.Apply)
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("CVAR_UPDATE")
owner:SetScript("OnEvent", function(_, event, cvar)
    if not IF.db then return end
    if pending or (event == "CVAR_UPDATE" and IF.KeysCVar(cvar)) then
        O.Apply()
        O.ApplyKeys()
    end
end)
