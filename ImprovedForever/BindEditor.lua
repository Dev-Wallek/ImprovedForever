-- The Bindings tab: down the left what can be bound, in lists (L1 / R1,
-- L2 / R2 too): the wheels, the addon's other things (Misc), spells,
-- items, macros, emotes and the game's windows, a card each with its press;
-- beside it a drawing of the controller (each button marked when something
-- of ours is on it, red when two things clash there), the press of the
-- card picked lit. Left / right change a spell's rank, up / down the card.
-- Cross on a card starts a binding with the pad: the D-pad moves a cursor
-- over the drawing's buttons, Cross picks one (the last picked is the one
-- pressed, the ones before it held; the last picked again: twice), Square
-- saves it (moved from its press before; taking a press from something
-- else asks first), Circle cancels, Triangle clears the card's binding.
-- With the mouse or keyboard in hand a box asks for the press instead
-- (Recorder.lua).
-- On a PlayStation controller the touchpad shows its four corners: an
-- action bound by clicking the pad goes on the corner under the finger
-- (Touchpad.lua). Triangle on an action on a corner clears it, held turns
-- the corner off.
-- The other tabs still bind their own things, through Binds.lua, so they
-- warn the same way.
-- Each card also has a keyboard / mouse press (Binds.lua: a key, or a
-- modified click on an item; an action's: a key, Override.lua): recording
-- takes a key or a click as well as a controller press, and it goes on the
-- press of the input used. A click on a card records, a right-click clears
-- its keyboard / mouse press (else its controller one). With the mouse and
-- keyboard in hand (or the game's Gamepad UI off) the drawing is the
-- keyboard's: twelve keys in three crosses (1 2 3 4, Z X C V, Q E R F), the
-- Alt / Ctrl / Shift chips making another layer of them; a click on a key
-- binds the card picked there, a right-click clears it. The Gamepad UI off,
-- the list holds only what takes a key, its key on the right.
local _, IF = ...

local K = IF.ConfigKit
local KC = K.C
local menu = IF.Menu
local B = IF.Binds
local touch = IF.Touch

local UI = IF.UI

local TEX = "Interface\\AddOns\\ImprovedForever\\textures\\"
local LIST_W = 310

-- The drawing (tools/make_controller.py), the press picked over it
-- (PRESS_H), what runs on that press under it: the three one block in the
-- middle of the column, the drawing as big as the column lets it (its
-- controller DRAWN_W of its width, the rest see-through; ART_PAD clear on
-- each side; up to MAX_SCALE)
local ART_W, ART_H, DRAWN_W, MAX_SCALE = 512, 256, 400, 1.8
local PRESS_H, RUNS_H, MSG_H, TIP_H, ART_PAD = 20, 22, 20, 54, 48
local ART_TOP = PRESS_H + 6

-- Its buttons: where they sit on the drawing (its pixels, y down), their
-- glyph's size; the touchpad's corners (region) in its recess
local SPOTS = {
    { key = "PADLTRIGGER", x = 148, y = 22 }, { key = "PADRTRIGGER", x = 364, y = 22 },
    { key = "PADLSHOULDER", x = 148, y = 56 }, { key = "PADRSHOULDER", x = 364, y = 56 },
    { key = "PADDUP", x = 128, y = 80, size = 28 }, { key = "PADDDOWN", x = 128, y = 140, size = 28 },
    { key = "PADDLEFT", x = 98, y = 110, size = 28 }, { key = "PADDRIGHT", x = 158, y = 110, size = 28 },
    { key = "PAD4", x = 384, y = 80, size = 28 }, { key = "PAD1", x = 384, y = 140, size = 28 },
    { key = "PAD3", x = 354, y = 110, size = 28 }, { key = "PAD2", x = 414, y = 110, size = 28 },
    { key = "PADLSTICK", x = 196, y = 158, size = 38 }, { key = "PADRSTICK", x = 316, y = 158, size = 38 },
    { key = "PADBACK", x = 256, y = 96, size = 40 },
    { key = "TOUCH:upleft", region = "upleft", x = 232, y = 84, size = 20 },
    { key = "TOUCH:upright", region = "upright", x = 280, y = 84, size = 20 },
    { key = "TOUCH:downleft", region = "downleft", x = 232, y = 108, size = 20 },
    { key = "TOUCH:downright", region = "downright", x = 280, y = 108, size = 20 },
    { key = "PADSOCIAL", x = 178, y = 74, size = 24 }, { key = "PADFORWARD", x = 334, y = 74, size = 24 },
}
local SPOT = {}
local HOLDKEY = {}
for _, k in ipairs(B.HOLDS) do HOLDKEY[k] = true end
for _, s in ipairs(SPOTS) do SPOT[s.key] = s end

-- key: the button of the card picked's press (or a touchpad corner), nil
-- when it is on none; spec: that press; selAction: the card picked (its
-- action, a binding's id); list: its list; popup: a confirmation up
-- ({ onAccept })
local P = { list = 1, mods = {} }
B.Editor = P
-- (its messages under the drawing, not over the legend: Menu.lua; keys
-- alone, no legend: P:Arrange)
P.ShowsToast = true
P.mouseLegend = true

-- A touchpad's corners: on a PlayStation controller, or from Steam Input's corner keys
-- (Touchpad.lua). The touchpad click (PADBACK) is the touchpad's on a PlayStation controller
-- only; elsewhere the same button is View / Minus
local function HasTouchpad()
    return touch.HasCorners()
end

-- A touchpad click made now: PADBACK on a PlayStation controller, or one of Steam Input's corner
-- keys (the Recorder's info.cornerKey)
local function IsTouchClick(pressed, info)
    return pressed == "PADBACK" and (touch.ClickIsPad() or (info ~= nil and info.cornerKey == true))
end

-- Under Steam Input with its corner keys the game sees an Xbox pad: View (PADBACK) is the
-- Create button, drawn where it is; that pad has no Share
local function SteamPad()
    return touch.HasCorners() and not touch.ClickIsPad()
end

-- Where a button is drawn (the drawing's pixels) and its size
local function Pos(s)
    if s.key == "PADBACK" and SteamPad() then
        local create = SPOT.PADSOCIAL
        return create.x, create.y, create.size
    end
    return s.x, s.y, s.size or 30
end

local function Visible(s)
    if s.region then return HasTouchpad() end
    if s.key == "PADBACK" then return not touch.ClickIsPad() end
    if s.key == "PADSOCIAL" then return not SteamPad() end
    return true
end

local function Region()
    return P.key and SPOT[P.key].region
end

---------------------------------------------------------------------------
-- What is bound where, read once a drawing
---------------------------------------------------------------------------
local function Snapshot()
    local bySpec = {}
    for _, def in ipairs(B.All()) do
        for _, spec in ipairs(def.specs()) do
            bySpec[spec] = bySpec[spec] or {}
            table.insert(bySpec[spec], def)
        end
    end
    return bySpec
end

local function Clashes(defs, spec)
    for i = 1, #(defs or {}) do
        for j = i + 1, #defs do
            if B.Clash(defs[i], defs[j], spec) then return true end
        end
    end
    return false
end


---------------------------------------------------------------------------
-- Presses: a spec, or a touchpad corner ("TOUCH:upleft")
---------------------------------------------------------------------------
local function CornerOf(press)
    return press and press:match("^TOUCH:(%a+)")
end

-- (a corner's double tap press: "TOUCH:downright:double"; with L2 / R2 held:
-- "TOUCH:downright:LT")
local function IsDoubleTap(press)
    return press ~= nil and press:match(":double$") ~= nil
end

local function LayerOfPress(press)
    return press and press:match(":(%u+)$")
end
local PART_KEY = { LB = "LB", RB = "RB", LT = "LT", RT = "RT" }
-- "L1 + R2" of a layer, each with its glyph at size
local function LayerText(layer, size)
    local parts = {}
    for part in layer:gmatch("%u%u") do
        local key = PART_KEY[part]
        parts[#parts + 1] = key and ((size and (IF.GlyphText(key, size) .. " ") or "") .. IF.ButtonName(key)) or part
    end
    return table.concat(parts, " + ")
end

-- The touchpad click's name (with its glyph at size): PADBACK's on a PlayStation controller;
-- under Steam Input (an Xbox pad to the game, PADBACK its View) a plain "Touchpad"
local function TouchText(size)
    return touch.ClickIsPad() and B.Text("PADBACK", size) or IF.ButtonName("TOUCHPAD")
end

-- "L1 + R3" (with glyphs at size), a corner: the touchpad's, and which
local function PressText(press, size)
    local region = CornerOf(press)
    if region then
        local layer = LayerOfPress(press)
        return (layer and (LayerText(layer, size) .. " + ") or "") .. TouchText(size)
            .. "  |cff9d917a·|r  " .. touch.REGION_LABELS[region]
            .. (IsDoubleTap(press) and "  |cff9d917a(double tap)|r" or "")
    end
    return B.Text(press, size)
end

-- Every action on a press: action -> { press... } (a crossbar slot or an
-- override binding, Binds.lua; a touchpad corner)
local function ActionPresses()
    local map = {}
    local function add(action, press)
        map[action] = map[action] or {}
        table.insert(map[action], press)
    end
    for _, def in ipairs(B.All()) do
        if def.kind == "action" then
            local spec = def.specs()[1]
            local action = spec and B.ActionOn(spec)
            if action then add(action, spec) end
        end
    end
    if HasTouchpad() then
        for _, region in ipairs(touch.REGIONS) do
            local action = touch.GetSettings().regions[region]
            if touch.IsBound(action) then add(action, "TOUCH:" .. region) end
            local twice = touch.DoubleOf(region)
            if twice then add(twice, "TOUCH:" .. region .. ":double") end
            for _, layer in ipairs(touch.LAYERS) do
                local held = touch.LayerAction(region, layer)
                if held then add(held, "TOUCH:" .. region .. ":" .. layer) end
            end
        end
    end
    return map
end

local function KeyOfAction(action)
    for key, a in pairs(IF.Override.KeySettings()) do
        if a == action then return key end
    end
end

-- A card's presses: a binding's own, an action's where it is
local function PressesOf(e, map)
    if not e then return {} end
    if e.def then
        -- (a binding that can go on a touchpad corner too, def.corner: the corner is its press)
        if not ((e.def.corner or IF.Actions.IsWindow(e.def.id)) and HasTouchpad()) then return e.def.specs() end
        local list = {}
        for _, spec in ipairs(e.def.specs()) do list[#list + 1] = spec end
        for _, press in ipairs((map or ActionPresses())[e.def.id] or {}) do list[#list + 1] = press end
        return list
    end
    map = map or ActionPresses()
    -- (a spell with ranks: the presses of whichever rank is on them)
    if e.ranks then
        local list = {}
        for _, r in ipairs(e.ranks) do
            for _, press in ipairs(map["spell:" .. r.id] or {}) do list[#list + 1] = press end
            for _, press in ipairs(map[IF.Actions.PinnedRank(r.id)] or {}) do list[#list + 1] = press end
        end
        return list
    end
    return map[e.action] or {}
end

-- The rank of a spell card that is bound ("Rank 2"), or nil
local function BoundRank(e, map)
    if not (e and e.ranks and #e.ranks > 1) then return nil end
    for i, r in ipairs(e.ranks) do
        local pinned = IF.Actions.PinnedRank(r.id)
        if (map["spell:" .. r.id] or {})[1] or KeyOfAction("spell:" .. r.id)
            or (map[pinned] or {})[1] or KeyOfAction(pinned) then
            return r.rank or ("Rank " .. i)
        end
    end
end

-- A card's keyboard / mouse press: a binding's, an action's key; or nil
-- (exact: a rank pinned on a key is skipped unless it is the card's own action)
local function KeyOf(e, exact)
    if not e then return nil end
    if e.def then return B.KeyBind(e.def) end
    for key, action in pairs(IF.Override.KeySettings()) do
        if action == e.action then return key end
        if e.ranks then
            for _, r in ipairs(e.ranks) do
                if action == "spell:" .. r.id or (not exact and action == IF.Actions.PinnedRank(r.id)) then return key end
            end
        end
    end
end

-- Does a card take one at all (a binding with a run, a button or a click;
-- any action)
local function TakesKey(e)
    if not e then return false end
    if e.def then return B.TakesKey(e.def) end
    return e.action ~= nil
end

local function Mouse()
    return not IF.Input.Pad()
end

-- The game's Gamepad UI off: no controller presses, the keyboard's alone
local function KeysOnly()
    return not IF.Input.PadEnabled()
end

-- The keyboard's drawing (twelve keys) instead of the controller's: with
-- the mouse and keyboard in hand, or the Gamepad UI off
-- Only with the Immersion module: its action bar (bottom right) shows these
-- twelve keys; without it, the list alone with the Gamepad UI off, else the
-- controller's drawing
local function HasKeyBar()
    local IN = IF.Interface
    return IN ~= nil and IN.GamepadBar ~= nil
end

local function KeyView()
    return HasKeyBar() and (KeysOnly() or Mouse())
end

-- The twelve keys, in three crosses (as the crossbar's slots): the keys of
-- each cross left, top, bottom, right. Alt / Ctrl / Shift held make another
-- layer of them (a key's spec: "ALT-CTRL-SHIFT-1")
local KB_GROUPS = B.KEY_GROUPS
local KB_CELLS = { { -1, 0 }, { 0, -1 }, { 0, 1 }, { 1, 0 } }
local KB_MODS = { { "ALT", "Alt" }, { "CTRL", "Ctrl" }, { "SHIFT", "Shift" } }
local KB_D, KB_OFF = 52, 28
local KB_W, KB_H = 400, 150
local KB_X = { 66, 200, 334 }
local KB_Y = 58

-- "ALT-CTRL-F2" -> { ALT = true, CTRL = true }, "F2"
local function SplitKey(spec)
    local mods, base = {}, spec
    while base do
        local mod, rest = base:match("^(%u+)%-(.+)$")
        if not (mod and (mod == "ALT" or mod == "CTRL" or mod == "SHIFT")) then break end
        mods[mod] = true
        base = rest
    end
    return mods, base
end

---------------------------------------------------------------------------
-- The lists: what can be bound, a card each: what it does under its name,
-- its press on its right (bound: the card washed)
---------------------------------------------------------------------------
-- Ours: the wheels (wheels = true), or the rest (not the actions on
-- presses: they are in the lists they come from; not the touchpad click)
local function Ours(wheels)
    local entries = {}
    for _, def in ipairs(B.All()) do
        if def.kind ~= "action" and def.id ~= "touch" and (def.group == "Wheels") == wheels then
            -- (a wheel: its name, the list says it's one)
            local name = wheels and def.label:gsub(" wheel$", "") or def.label
            entries[#entries + 1] = { action = def.id, name = name, icon = def.icon, sub = def.desc, def = def }
        end
    end
    return entries
end

-- Each card's presses
local function WithPresses(entries)
    local map = ActionPresses()
    for _, e in ipairs(entries) do
        local press = not e.header and PressesOf(e, map)[1]
        if press then e.press = PressText(press, 14) end
        local key = not e.header and KeyOf(e)
        e.key = key and B.KeyText(key) or nil
        e.rank = not e.header and BoundRank(e, map) or nil
        e.takesKey = TakesKey(e)
    end
    return entries
end

local function Lists()
    local lists = {}
    -- (keys only: the cards that take one)
    local function add(key, label, fn)
        lists[#lists + 1] = { key = key, label = label, entries = function()
            local entries = WithPresses(fn())
            if not KeysOnly() then return entries end
            local list = {}
            for _, e in ipairs(entries) do
                if e.header or e.takesKey then list[#list + 1] = e end
            end
            return list
        end }
    end
    if #Ours(true) > 0 and not KeysOnly() then add("wheels", "Wheels", function() return Ours(true) end) end
    for _, list in ipairs(IF.Actions.CATALOG) do add(list.key, list.label, list.entries) end
    add("interface", "Interface", function() return touch.InterfaceEntries() end)
    -- Last, Misc: our other bindings, then our windows (Reload too) not
    -- already among them
    add("misc", "Misc", function()
        local entries, named = Ours(false), {}
        for _, e in ipairs(entries) do named[e.name] = true end
        for _, e in ipairs(touch.InterfaceEntries(true, true)) do
            if not named[e.name] then entries[#entries + 1] = e end
        end
        return entries
    end)
    return lists
end

-- The card picked
function P:Entry()
    local p = self.picker
    return p and p.def and p.entries and p.index and p.entries[p.index]
end

function P:OpenPicker()
    local lists = Lists()
    self.picker:Open({
        lists = lists, list = math.min(self.list, #lists),
        chooseVerb = "Bind",
        -- (the card picked kept through a change)
        current = function() return P.selAction end,
        -- (the keyboard's drawing: its keyboard / mouse press)
        right = function(e)
            local rank = e.rank and ("|cffb8a97a" .. e.rank .. "|r  ") or ""
            if not (KeyView() or KeysOnly()) then return e.press and (rank .. e.press) or e.press end
            return e.key and (rank .. e.key) or "|cff6f6452—|r"
        end,
        bound = function(e) return e.press ~= nil or e.key ~= nil end,
        status = function()
            local e = P:Entry()
            if not e then return "" end
            local press = PressesOf(e)[1]
            local key = KeyOf(e)
            if KeysOnly() then return "|cffffffff" .. (e.name or "") .. "|r:  " .. (key and B.KeyText(key) or "no key") end
            return "|cffffffff" .. (e.name or "") .. "|r:  " .. (press and PressText(press, 14) or "no controller press")
                .. (TakesKey(e) and ("  ·  " .. (key and B.KeyText(key) or "no key")) or "")
        end,
        -- (a pick only picks: a key of the drawing, or its "Press a key"
        -- button, or Square, binds it)
        onChoose = function() if KeysOnly() and not KeyView() then P:Bind() end end,
        onAlt = function() P:Unbind((Mouse() or KeysOnly()) and "key") end,
    })
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function NewSpot(parent, s)
    local size = s.size or 30
    local b = K.NewFrame("Frame", nil, parent)
    b:SetSize(size + 8, size + 8)
    b:SetPoint("CENTER", parent, "TOPLEFT", s.x, -s.y)
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(TEX .. "ic_slot_glow")
    b.glow:SetBlendMode("ADD")
    b.glow:SetSize(size * 2, size * 2)
    b.glow:SetPoint("CENTER")
    b.ring = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.ring:SetTexture(TEX .. "ic_ring_dash")
    b.ring:SetSize(size + 12, size + 12)
    b.ring:SetPoint("CENTER")
    if s.region then
        -- A corner: what it runs, or a "+"
        b.icon = K.RoundIcon(b, size, "ARTWORK")
        b.icon:SetPoint("CENTER")
        b.plus = K.Text(b, 14, KC.dimGold, "OVERLAY")
        b.plus:SetPoint("CENTER", 0, 1)
        b.plus:SetText("+")
    else
        b.glyph = K.Glyph(b, size)
        b.glyph:SetPoint("CENTER")
        -- what is on the button: its icon, the glyph small under it
        b.icon = K.RoundIcon(b, size - 4, "ARTWORK")
        b.icon:SetDrawLayer("ARTWORK", 2)
        b.icon:SetPoint("CENTER")
        b.icon:Hide()
        -- red lock: the card picked can't go on this button (the game's own)
        b.block = b:CreateTexture(nil, "OVERLAY", nil, 3)
        b.block:SetSize(math.max(14, size * 0.6), math.max(14, size * 0.6))
        b.block:SetPoint("CENTER", b, "BOTTOMRIGHT", -4, 4)
        local atlas = IF.HasAtlas("Professions-Icon-Lock") and "Professions-Icon-Lock"
            or IF.HasAtlas("AdventureMapIcon-Lock") and "AdventureMapIcon-Lock"
        if atlas then b.block:SetAtlas(atlas) else b.block:SetTexture("Interface\\PetBattles\\PetBattle-LockIcon") end
        b.block:SetDesaturated(true)
        b.block:SetVertexColor(1, 0.25, 0.2)
        b.block:Hide()
    end
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.dot:SetTexture(TEX .. "ic_dot")
    b.dot:SetSize(10, 10)
    b.dot:SetPoint("CENTER", b, "TOPRIGHT", -4, -4)
    return b
end

---------------------------------------------------------------------------
-- The keyboard's drawing: twelve keys in three crosses, chips for the layer
-- (Alt / Ctrl / Shift) and one to press a key not among them
---------------------------------------------------------------------------
-- The layer's prefix: "ALT-CTRL-"
local function ModPrefix()
    local text = ""
    for _, mod in ipairs(KB_MODS) do
        if P.mods[mod[1]] then text = text .. mod[1] .. "-" end
    end
    return text
end

local function NewKeySpot(parent, key, x, y)
    local b = K.NewFrame("Button", nil, parent)
    b:SetSize(KB_D, KB_D)
    b:SetPoint("CENTER", parent, "TOPLEFT", x, -y)
    -- (only the middle takes the mouse: the crosses' diamonds overlap in their corners)
    local inset = (KB_D - KB_OFF) / 2
    b:SetHitRectInsets(inset, inset, inset, inset)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.base = key
    b.glow = b:CreateTexture(nil, "BACKGROUND")
    b.glow:SetTexture(TEX .. "ic_slot_glow")
    b.glow:SetBlendMode("ADD")
    b.glow:SetSize(KB_D * 1.9, KB_D * 1.9)
    b.glow:SetPoint("CENTER")
    b.fill = b:CreateTexture(nil, "ARTWORK", nil, 0)
    b.fill:SetTexture(TEX .. "ic_key_diamond")
    b.fill:SetAllPoints()
    b.line = b:CreateTexture(nil, "ARTWORK", nil, 1)
    b.line:SetTexture(TEX .. "ic_key_diamond_line")
    b.line:SetAllPoints()
    b.icon = K.RoundIcon(b, 26, "ARTWORK")
    b.icon:SetDrawLayer("ARTWORK", 2)
    b.icon:SetPoint("CENTER")
    b.big = K.Text(b, 17, KC.cream, "OVERLAY")
    b.big:SetPoint("CENTER", 0, 1)
    b.big:SetText(key)
    b.small = K.Text(b, 11, KC.cream, "OVERLAY")
    b.small:SetPoint("BOTTOM", b, "BOTTOM", 0, 9)
    b.small:SetText(key)
    b.dot = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.dot:SetTexture(TEX .. "ic_dot")
    b.dot:SetSize(8, 8)
    b.dot:SetPoint("CENTER", b, "TOP", 0, -7)
    b:SetScript("OnEnter", function(self) P.hover = self.spec menu.Render() end)
    b:SetScript("OnLeave", function() P.hover = nil menu.Render() end)
    b:SetScript("OnClick", function(self, button) P:ClickKey(self.spec, button) end)
    return b
end

local function NewChip(parent, text, w, onClick)
    local c = K.NewFrame("Button", nil, parent)
    c:SetSize(w, 22)
    c.box = K.Box(c, 4, 1, "BACKGROUND")
    c.box:SetColors(KC.boxBg, 0.95, KC.info, 0.55)
    c.text = K.Text(c, 12, KC.cream)
    c.text:SetPoint("CENTER", 0, 1)
    c.text:SetText(text)
    c:SetScript("OnClick", onClick)
    return c
end

function P:BuildKeys(group)
    local f = self.frame
    local kb = K.NewFrame("Frame", nil, group)
    kb:SetSize(KB_W, KB_H)
    kb:Hide()
    f.kb = kb
    f.keys = {}
    for g, keys in ipairs(KB_GROUPS) do
        for i, key in ipairs(keys) do
            local cell = KB_CELLS[i]
            f.keys[key] = NewKeySpot(kb, key, KB_X[g] + cell[1] * KB_OFF, KB_Y + cell[2] * KB_OFF)
        end
    end
    -- Under them: the layer's chips (a click turns one on / off; the keys
    -- held do too), and the key to press for a key not on the drawing
    local y = KB_Y + KB_OFF + KB_D / 2 + 20
    local widths = { 56, 56, 56, 100 }
    local x = (KB_W - (56 * 3 + 100 + 8 * 3)) / 2
    f.chips = {}
    for i, mod in ipairs(KB_MODS) do
        local c = NewChip(kb, mod[2], widths[i], function()
            P.mods[mod[1]] = not P.mods[mod[1]] or nil
            menu.Render()
        end)
        c.mod = mod[1]
        c:SetPoint("LEFT", kb, "TOPLEFT", x, -y)
        x = x + widths[i] + 8
        f.chips[i] = c
    end
    f.record = NewChip(kb, "Press a key", widths[4], function() P:Bind() end)
    f.record:SetPoint("LEFT", kb, "TOPLEFT", x, -y)
    kb:SetScript("OnShow", function(self) self:RegisterEvent("MODIFIER_STATE_CHANGED") end)
    kb:SetScript("OnHide", function(self) self:UnregisterEvent("MODIFIER_STATE_CHANGED") end)
    kb:SetScript("OnEvent", function()
        P.mods = { ALT = IsAltKeyDown() or nil, CTRL = IsControlKeyDown() or nil, SHIFT = IsShiftKeyDown() or nil }
        menu.Render()
    end)
end

-- A click on a key: the card picked onto it (the layer's); a right-click
-- clears it
function P:ClickKey(spec, button)
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    if button == "RightButton" then return self:ClearKey(spec) end
    local e = self:Entry()
    if not e then return menu.Toast("Pick something on the left first", true) end
    if not TakesKey(e) then return menu.Toast((e.name or "It") .. " has no keyboard press", true) end
    if e.def then
        local ok, why = B.KeyFits(e.def, spec)
        if not ok then return menu.Toast(why, true) end
    end
    self:BindKey(e, spec)
end

function P:ClearKey(spec)
    local O = IF.Override
    local defs, action = B.KeyBound(spec), O.KeyAction(spec)
    if #defs == 0 and not action then return menu.Toast(B.KeyText(spec) .. " is free") end
    for _, def in ipairs(defs) do B.SetKey(def.id, nil) end
    if action then O.SetKey(spec, nil) end
    menu.Toast(B.KeyText(spec) .. " cleared")
    self.picker:LoadList()
    menu.Render()
end

-- The room it needs (Menu.lua scales it down into a smaller container): its list, the drawing, the margins
P.minWidth, P.minHeight = 8 + LIST_W + 10 + ART_W + 8, 590

function P:Build(parent)
    local stage = parent:GetParent() or parent
    local f = K.NewFrame("Frame", nil, stage)
    f:SetAllPoints(stage)
    f:Hide()
    self.frame = f

    -- Left: what can be bound (its lists in a bar along its top, as the
    -- auction window's categories; a card each, one a row)
    self.picker = UI.CardPicker(f, 1, 46, menu.Render, "LB", "RB")
    self.picker:SetPoint("TOPLEFT", 8, -8)
    self.picker:SetPoint("BOTTOMLEFT", 8, 8)
    self.picker:SetWidth(LIST_W)

    -- Beside it: the press of the card picked, the controller and its
    -- buttons, what runs on that press
    f.mid = K.NewFrame("Frame", nil, f)
    f.mid:SetPoint("TOPLEFT", self.picker, "TOPRIGHT", 10, 0)
    f.mid:SetPoint("BOTTOMRIGHT", -8, 8)
    local group = K.NewFrame("Frame", nil, f.mid)
    group:SetPoint("LEFT")
    group:SetPoint("RIGHT")
    f.group = group
    f.press = K.Text(group, 14, KC.cream)
    f.press:SetPoint("TOP", group, "TOP", 0, -4)
    f.press:SetHeight(PRESS_H)
    f.press:SetJustifyH("CENTER")
    local art = K.NewFrame("Frame", nil, group)
    art:SetSize(ART_W, ART_H)
    art.tex = art:CreateTexture(nil, "BACKGROUND")
    art.tex:SetTexture(TEX .. "ic_controller")
    art.tex:SetAllPoints()
    f.art = art
    f.spots = {}
    for _, s in ipairs(SPOTS) do f.spots[s.key] = NewSpot(art, s) end
    self:BuildKeys(group)
    f.runs = K.ChatText(group, 12, KC.help)
    f.runs:SetJustifyH("CENTER")
    -- Under it, the panel's messages (ShowsToast: not over the legend)
    f.msg = K.ChatText(group, 13, KC.grey)
    f.msg:SetPoint("TOP", f.runs, "BOTTOM", 0, -6)
    f.msg:SetJustifyH("CENTER")

    -- Under the drawing's lines: how to bind the card picked (Square), its rank (left / right)
    f.tip = K.ChatText(group, 13, KC.cream2)
    f.tip:SetPoint("TOP", f.msg, "BOTTOM", 0, -4)
    f.tip:SetJustifyH("CENTER")

    -- The confirmation box (P:Confirm), over the page: the panel's own
    -- window look (its title in its bar, its focus glow: it has the pad),
    -- above the panel (FULLSCREEN_DIALOG) and its tabs
    local d = UI.Window(nil, 440, 150, true)
    d:SetFrameStrata("TOOLTIP")
    d:SetPoint("CENTER", f, "CENTER", 0, 0)
    d:SetTitle("Replace binding?")
    IF.Focus.Glow(d, true)
    d.text = K.Text(d, 15, KC.cream)
    d.text:SetJustifyH("CENTER")
    d.text:SetWordWrap(true)
    d.text:SetPoint("TOP", d, "TOP", 0, -40)
    d.text:SetWidth(390)
    d.text:SetSpacing(4)
    d.hintRow = K.NewFrame("Frame", nil, d)
    d.hintRow:SetSize(1, 30)
    d.hintRow:SetPoint("BOTTOM", d, "BOTTOM", 0, 22)
    d.hints = {}
    for i = 1, 2 do
        d.hints[i] = K.Hint(d.hintRow, function(press) P:Press(press) end)
    end
    d:EnableMouseWheel(true)
    d:SetScript("OnMouseWheel", function(_, delta) P:RankStep(delta > 0 and -1 or 1) end)
    d:Hide()
    self.dialog = d
    -- The buttons held for a layer, read as they go down and up
    local poll = K.NewFrame("Frame", nil, f)
    poll:SetScript("OnUpdate", function() P:PollLayer() end)
    f.mid:SetScript("OnSizeChanged", function() P:Layout() end)
    self:Layout()
end

-- L1 / L2 / R1 / R2 held: the drawing shows that set of presses
function P:PollLayer()
    if not (self.frame and self.frame:IsShown()) or KeyView() or not IsKeyDown then return end
    local list = {}
    -- (binding with the pad: the shoulders and triggers picked are the layer shown)
    local cp = self.compose
    for _, key in ipairs(B.HOLDS) do
        if cp and cp.set[key] or (not cp and IsKeyDown(key)) then list[#list + 1] = key end
    end
    -- (nothing held, nothing being bound: the layer of the card's own press, if it has one)
    if #list == 0 and not cp then
        local press = PressesOf(self:Entry())[1]
        local held = press and B.Parse(press)
        if held then
            local on = {}
            for _, k in ipairs(B.HeldList(held)) do on[k] = true end
            for _, key in ipairs(B.HOLDS) do
                if on[key] then list[#list + 1] = key end
            end
        end
    end
    local text = table.concat(list, "+")
    if text ~= (self.layerText or "") then
        self.layerText, self.layerList = text, list
        menu.Render()
    end
end

-- The drawing as big as the column lets it, the block placed for it
function P:Layout()
    local f = self.frame
    local w, h = f.mid:GetSize()
    if not w or w <= 0 then return end
    local keys = KeyView()
    local art = keys and f.kb or f.art
    local artW, artH, drawn = ART_W, ART_H, DRAWN_W
    if keys then artW, artH, drawn = KB_W, KB_H, KB_W end
    local scale = math.min(MAX_SCALE, (w - 2 * ART_PAD) / drawn, (h - ART_TOP - 8 - RUNS_H - MSG_H - TIP_H) / artH)
    local height = artH * scale
    f.group:SetHeight(ART_TOP + height + 8 + RUNS_H + MSG_H + TIP_H)
    art:SetSize(artW, artH)
    art:SetScale(scale)
    -- (a scaled frame's offsets are in its own units)
    art:ClearAllPoints()
    art:SetPoint("TOP", f.group, "TOP", 0, -ART_TOP / scale)
    f.runs:ClearAllPoints()
    f.runs:SetPoint("TOP", f.group, "TOP", 0, -(ART_TOP + height + 8))
end

-- The layer the keys drawing shows ("ALT-CTRL-"), for the bar under it to follow; nil when
-- the editor's keys aren't up
function P:KeyLayer()
    if not (self.frame and self.frame:IsShown() and KeyView()) then return nil end
    return ModPrefix()
end

-- The crossbar's bar (1 left, 2 right, 3 both) the L2 / R2 held pick, for the pad's bar to
-- show while a press is recorded on the controller; nil otherwise
function P:PadBar()
    if not (self.frame and self.frame:IsShown()) or KeyView() then return nil end
    -- (only while a press is being recorded: Square)
    if not (IF.Recorder and IF.Recorder.IsActive()) then return nil end
    local N = IF.Native
    return N and N.HeldBar and N.HeldBar() or nil
end

function P:Show()
    self:OpenPicker()
    self:Layout()
    self.frame:Show()
end

-- The left stick (Menu.lua): up / down the cards
function P:StickStep(dir)
    if self.compose then return end
    if self.popup then return self:RankStep(dir) end
    self.picker:Press(dir < 0 and "UP" or "DOWN")
end

function P:Hide()
    self.compose = nil
    -- (an open confirmation is a no)
    if self.popup then self:AnswerPopup(false) end
    self.frame:Hide()
end

---------------------------------------------------------------------------
-- Binding
---------------------------------------------------------------------------
-- After a change: the cards' presses again
local function Done(text, warn)
    menu.Toast(text, warn)
    P.picker:LoadList()
    menu.Render()
end

-- Taking a press from something else asks first: a box over the page (the
-- game's dialog look), Cross replaces, Circle backs out
function P:Confirm(text, onAccept)
    if IF.InCombat() then return end
    self.popup = { onAccept = onAccept }
    local d = self.dialog
    d:SetTitle("Replace binding?")
    d.text:SetText(text)
    local x = 0
    for i, hint in ipairs({ K.H({ "A" }, "Replace", "A"), K.H({ "B" }, "Cancel", "B") }) do
        local h = d.hints[i]
        h:Set(hint)
        h:ClearAllPoints()
        h:SetPoint("LEFT", d.hintRow, "LEFT", x, 0)
        x = x + h:GetWidth() + 28
    end
    d.hintRow:SetWidth(math.max(1, x - 28))
    d:SetHeight(math.max(150, d.text:GetStringHeight() + 112))
    d:Show()
    menu.Render()
end

function P:AnswerPopup(accepted)
    local popup = self.popup
    self.popup = nil
    self.dialog:Hide()
    if popup and accepted then popup.onAccept() end
    menu.Render()
end

-- "L2 + Cross runs Journal.\nReplace it with Reload?"
local function ReplaceText(spec, names, name)
    return B.Text(spec, 16) .. " runs |cffffffff" .. names .. "|r.\nReplace it with |cffffffff" .. (name or "") .. "|r?"
end

-- An action as the press holds it: a crossbar slot holds a pinned rank as the plain spell
local function HeldAs(spec, action)
    if action and IF.Native.SlotOf(spec) then return (action:gsub(":rank$", "")) end
    return action
end

-- Is this the ID of the highest rank known of its spell
local function IsTopRank(id)
    for _, spell in ipairs(IF.GetSpellbookSpells()) do
        if spell.spellID == id then return true end
    end
    return false
end

-- The presses an action is on (a pinned rank: its crossbar presses too, unless it is the
-- top rank, which a crossbar slot cannot tell from "Highest"; a plain spell
-- on an override press means "Highest" and stays out)
local function PressesHolding(action)
    local map = ActionPresses()
    local list = {}
    for _, press in ipairs(map[action] or {}) do list[#list + 1] = press end
    local plain = (action:gsub(":rank$", ""))
    if plain ~= action and not IsTopRank(tonumber(plain:match("^spell:(%d+)$"))) then
        for _, press in ipairs(map[plain] or {}) do
            if IF.Native.SlotOf(press) then list[#list + 1] = press end
        end
    end
    return list
end

-- Takes an action off every press it is on but keep (a spec or a corner)
local function TakeOff(action, keep)
    for _, press in ipairs(PressesHolding(action)) do
        if press ~= keep then
            local region = CornerOf(press)
            if region and LayerOfPress(press) then touch.SetLayerAction(region, LayerOfPress(press), "none")
            elseif region and IsDoubleTap(press) then touch.SetDouble(region, "none")
            elseif region then touch.SetAction(region, "none")
            else B.SetAction(press, nil) end
        end
    end
end

-- One of ours onto a press (moved from where it was)
function P:BindDef(def, spec, confirmed)
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    local text = B.Text(spec)
    if B.Has(def, spec) then return menu.Toast(def.label .. " is on " .. text .. " already") end
    local gone = B.Conflicts(def.id, spec)
    if #gone > 0 and not confirmed then
        return self:Confirm(ReplaceText(spec, B.Names(gone), def.label), function() P:BindDef(def, spec, true) end)
    end
    local from = def.specs()[1]
    B.Assign(def.id, spec)
    Done(def.label .. ": " .. text .. (from and (" (was " .. B.Text(from) .. ")") or "")
        .. (#gone > 0 and (", " .. B.Names(gone) .. " unbound") or ""), #gone > 0)
end

-- A spell, item, macro, emote or window onto a press (a crossbar press: in
-- its slot, Native.lua; else Override.lua), moved from where it was
function P:BindAction(e, spec, confirmed)
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    local O = IF.Override
    local text = B.Text(spec)
    local there = B.ActionOn(spec)
    if there == HeldAs(spec, e.action) then return menu.Toast((e.name or "") .. " is on " .. text .. " already") end
    local id = "action:" .. spec
    local gone = B.Conflicts(id, spec)
    -- (what is there: ours that clash, and the action on it, the game's
    -- crossbar slot's too)
    local names = {}
    for _, def in ipairs(gone) do names[#names + 1] = def.label end
    if there then names[#names + 1] = O.ActionLabel(there) or there end
    if #names > 0 and not confirmed then
        return self:Confirm(ReplaceText(spec, table.concat(names, ", "), e.name), function() P:BindAction(e, spec, true) end)
    end
    local from = PressesHolding(e.action)
    B.Take(id, spec)
    if B.SetAction(spec, e.action, e.name, e.icon) == false then
        return Done(text .. ": couldn't put " .. (e.name or "it") .. " there", true)
    end
    TakeOff(e.action, spec)
    local held, pressed = B.Parse(spec)
    Done((e.name or "") .. ": " .. text .. (from[1] and (" (was " .. PressText(from[1]) .. ")") or "")
        .. (#gone > 0 and (", " .. B.Names(gone) .. " unbound") or "")
        .. (O.OutOfCombatOnly(spec) and " (out of combat only: " .. B.Text(B.Spec(held, pressed)) .. " stays the game's)" or ""),
        #gone > 0 or O.OutOfCombatOnly(spec))
end

-- An action onto a touchpad corner (the corner turned on), moved from
-- where it was
function P:BindCorner(region, e, confirmed, double, layer)
    local settings = touch.GetSettings()
    local from = layer and (settings.layers[layer] or {})[region]
        or (double and settings.doubles[region] or settings.regions[region])
    local where = PressText("TOUCH:" .. region) .. (double and " (double tap)" or "")
        .. (layer and (" (" .. LayerText(layer) .. " held)") or "")
    if from == e.action then return menu.Toast((e.name or "") .. " is on " .. where .. " already") end
    if touch.IsBound(from) and not confirmed then
        return self:Confirm(PressText("TOUCH:" .. region, 16) .. (double and " twice" or "") .. " runs |cffffffff"
            .. touch.ActionLabel(from) .. "|r.\nReplace it with |cffffffff" .. (e.name or "") .. "|r?",
            function() P:BindCorner(region, e, true, double, layer) end)
    end
    settings.enabled = true
    if layer then
        touch.SetLayerAction(region, layer, e.action)
    elseif double then
        touch.SetDouble(region, e.action)
    else
        touch.SetAction(region, e.action)
        TakeOff(e.action, "TOUCH:" .. region)
    end
    Done((e.name or "") .. ": " .. where
        .. (touch.IsBound(from) and from ~= e.action and (", " .. touch.ActionLabel(from) .. " off it") or ""))
end

-- A spell card's ranks (Rank 1... then Highest), the one picked first: left / right change it
local function RankList(e)
    local list = {}
    for i, r in ipairs(e.ranks) do list[i] = { id = r.id, rank = r.rank or ("Rank " .. i) } end
    list[#list + 1] = { id = e.ranks[#e.ranks].id, rank = "Highest" }
    return list
end

function P:RankIndex(e)
    self.rankSel = self.rankSel or {}
    local list = RankList(e)
    return math.max(1, math.min(#list, self.rankSel[e.action or e.name] or #list)), list
end

function P:RankMove(dir)
    local e = self:Entry()
    if not (e and e.ranks and #e.ranks > 1) then return false end
    local i, list = self:RankIndex(e)
    self.rankSel[e.action or e.name] = math.max(1, math.min(#list, i + dir))
    menu.Render()
    return true
end

-- Square (Cross too): the card picked onto a press made now (Recorder.lua).
-- An action clicked on the touchpad: the corner under the finger.
function P:Bind()
    local e = self:Entry()
    if not e or IF.InCombat() then return end
    -- (a spell with several ranks: which one first, then the binding as for any card)
    if e.ranks and #e.ranks > 1 then
        local i, list = self:RankIndex(e)
        local copy = {}
        for k, v in pairs(e) do copy[k] = v end
        -- (an explicit rank is pinned in the action; "Highest", the last, is not)
        copy.action = i < #list and IF.Actions.PinnedRank(list[i].id) or "spell:" .. list[i].id
        copy.ranks = nil
        return self:BindEntry(copy)
    end
    self:BindEntry(e)
end

-- A spell's ranks in the box over the page: the highest on top (the first, picked), up / down
-- (the stick, the wheel) move, Cross takes the one lit, Circle backs out
function P:ChooseRank(e, onPick)
    -- (Rank 1, Rank 2... then Highest, the top rank known now, picked first)
    local list = {}
    for i, r in ipairs(e.ranks) do list[i] = { id = r.id, rank = r.rank or ("Rank " .. i) } end
    list[#list + 1] = { id = e.ranks[#e.ranks].id, rank = "Highest" }
    local popup = { ranks = list, sel = #list, name = e.name }
    -- (the box is gone by the time it answers: the table kept here)
    popup.onAccept = function() onPick(list[popup.sel].id) end
    self.popup = popup
    self:DrawRanks()
end

function P:DrawRanks()
    local popup, d = self.popup, self.dialog
    if not (popup and popup.ranks) then return end
    local lines = { "|cffffffff" .. (popup.name or "") .. "|r: which rank?", "" }
    for i, r in ipairs(popup.ranks) do
        local label = r.rank
        lines[#lines + 1] = (i == popup.sel and "|cffffd100>  " .. label .. "|r" or "   " .. label)
    end
    d:SetTitle("Spell rank")
    d.text:SetText(table.concat(lines, "\n"))
    local x = 0
    for i, hint in ipairs({ K.H({ "A" }, "Choose", "A"), K.H({ "B" }, "Cancel", "B") }) do
        local h = d.hints[i]
        h:Set(hint)
        h:ClearAllPoints()
        h:SetPoint("LEFT", d.hintRow, "LEFT", x, 0)
        x = x + h:GetWidth() + 28
    end
    d.hintRow:SetWidth(math.max(1, x - 28))
    d:SetHeight(math.max(150, d.text:GetStringHeight() + 112))
    d:Show()
    menu.Render()
end

-- Up / down in the rank box
function P:RankStep(dir)
    local popup = self.popup
    if not (popup and popup.ranks) then return false end
    popup.sel = math.max(1, math.min(#popup.ranks, popup.sel + dir))
    self:DrawRanks()
    return true
end

function P:BindEntry(e)
    local def = e.def
    local o
    o = {
        title = "Bind " .. (e.name or ""), chord = true, double = true,
        -- (with the pad: no box, the press shows at the top of the drawing)
        inline = IF.Input.Pad(),
        -- (a key, a click on an item: its keyboard / mouse press)
        keys = TakesKey(e), clicks = def ~= nil and def.click ~= nil,
        acceptKey = function(spec)
            if def then return B.KeyFits(def, spec) end
            if B.IsClick(spec) then return false, (e.name or "It") .. " takes a key, not a click" end
            if spec == "ESCAPE" then return false, "Escape is the game's" end
            return true
        end,
        onKey = function(spec) P:BindKey(e, spec) end,
        accept = function(spec, info)
            if def then
                -- (the touchpad's click: the corner under the finger, for one that takes a corner)
                local held, base = B.Parse(spec)
                if (def.corner or IF.Actions.IsWindow(def.id)) and IsTouchClick(base, info)
                    and (not held or touch.LayerOf(held)) then
                    return true
                end
                return def.accepts(spec)
            end
            local held, pressed = B.Parse(spec)
            if IF.Override.Refusal(spec, e.action) then return false end
            if IsTouchClick(pressed, info) then return not held or touch.LayerOf(held) ~= nil end
            return B.ActionFits(spec)
        end,
        reject = function(spec)
            return B.GameOwns(spec) or (not def and IF.Override.Refusal(spec, e.action))
                or (def and def.refuse) or ((e.name or "It") .. " can't go on that press")
        end,
        onDone = function(spec, info)
            local held, pressed, double = B.Parse(spec)
            -- (a def with an action of its own, the corner's: any def with its button; else as the corner is)
            local cornerDef = def and (def.corner or IF.Actions.IsWindow(def.id))
            if def and not (cornerDef and IsTouchClick(pressed, info)) then return P:BindDef(def, spec) end
            if IsTouchClick(pressed, info) then
                local region = info and info.touch and touch.RegionAt(info.touch[1], info.touch[2])
                if not region then return menu.Toast("Click the touchpad in the corner you want", true) end
                return P:BindCorner(region, e, nil, double, touch.LayerOf(held))
            end
            P:BindAction(e, spec)
        end,
    }
    -- (the pad: its own cursor over the drawing, no box)
    if o.inline then return self:ComposeStart(e, o) end
    IF.Recorder.Start(o)
end

-- With the pad: the drawing's buttons walked with the D-pad, Cross picks, Square saves
-- The last button picked is the one pressed, the others are held. Only a
-- shoulder or a trigger can be held (B.HOLDS), so with R3 picked first and
-- L2 after it, R3 is still the one pressed: L2 + R3, never R3 + L2.
local function ComposeSpec(c)
    local n = #c.picked
    if n == 0 then return nil end
    local press = n
    if HOLDKEY[c.picked[n]] then
        for i = n - 1, 1, -1 do
            local k = c.picked[i]
            if not HOLDKEY[k] and not (SPOT[k] and SPOT[k].region) then
                press = i
                break
            end
        end
    end
    local last = c.picked[press]
    local held = {}
    for i = 1, n do
        if i ~= press then held[#held + 1] = c.picked[i] end
    end
    local region = SPOT[last] and SPOT[last].region
    return B.SpecOf(held, region and "PADBACK" or last, c.double and true or nil), region, held
end

local function ComposeSpots()
    local list = {}
    for _, sp in ipairs(SPOTS) do
        if Visible(sp) then list[#list + 1] = sp end
    end
    return list
end

function P:ComposeStart(e, o)
    local spots = ComposeSpots()
    local from = self.key and SPOT[self.key] and Visible(SPOT[self.key]) and self.key
    local c = { e = e, o = o, picked = {}, set = {}, cursor = from or (SPOT.PAD1 and "PAD1" or spots[1].key) }
    self.compose = c
    menu.Render()
end

function P:ComposeMove(name)
    local c = self.compose
    local cur = SPOT[c.cursor]
    local dx, dy = 0, 0
    if name == "LEFT" then dx = -1 elseif name == "RIGHT" then dx = 1 elseif name == "UP" then dy = -1 else dy = 1 end
    local best, bestScore
    for _, sp in ipairs(ComposeSpots()) do
        local sx, sy = Pos(sp)
        local cx, cy = Pos(cur)
        local ox, oy = sx - cx, sy - cy
        local along, across = ox * dx + oy * dy, math.abs(ox * dy) + math.abs(oy * dx)
        if along > 1 then
            local score = along + across * 2
            if not bestScore or score < bestScore then best, bestScore = sp.key, score end
        end
    end
    if best then c.cursor = best end
end

function P:ComposePick()
    local c = self.compose
    local key = c.cursor
    local n = #c.picked
    if c.set[key] then
        if c.picked[n] == key and not SPOT[key].region and not c.double
            and (c.o.double ~= false) and n >= 1 then
            -- (the last one again: pressed twice)
            c.double = true
            return
        end
        if c.picked[n] == key and c.double then c.double = nil end
        for i = #c.picked, 1, -1 do
            if c.picked[i] == key then table.remove(c.picked, i) end
        end
        c.set[key] = nil
        return
    end
    c.double = nil
    c.picked[n + 1] = key
    c.set[key] = true
    -- (a touchpad corner ends it: it's what is pressed)
end

-- A touchpad corner pressed while binding with the pad: that corner is the press (after the
-- buttons picked to hold with it), bound at once, as a touchpad click bound before the drawing
-- took the pad. Not binding: the card picked starts its binding onto it.
function P:OnCorner(region)
    if self.popup or KeysOnly() or not HasTouchpad() then return end
    -- (one click: the pad's own touchpad and Steam Input's key for it may both report it)
    local now = GetTime()
    if self.cornerAt and now - self.cornerAt < 0.3 then return end
    self.cornerAt = now
    local key = "TOUCH:" .. region
    if not (SPOT[key] and Visible(SPOT[key])) then return end
    if not self.compose then
        local e = self:Entry()
        if not e or e.header then return end
        self:Bind()
        if not self.compose then return menu.Render() end
    end
    local c = self.compose
    -- (a corner picked before: this one instead)
    for i = #c.picked, 1, -1 do
        local k = c.picked[i]
        if SPOT[k] and SPOT[k].region then
            c.set[k] = nil
            table.remove(c.picked, i)
        end
    end
    c.double = nil
    c.cursor = key
    c.picked[#c.picked + 1] = key
    c.set[key] = true
    self:ComposeSave()
    menu.Render()
end

-- The touchpad clicked (a PlayStation controller's own): the corner under the finger
function P:OnTouch()
    if not touch.ClickIsPad() then return end
    local x, y = touch.FingerPosition()
    local region = x and touch.RegionAt(x, y)
    if region then self:OnCorner(region) end
end

function P:ComposeLive()
    local c = self.compose
    if #c.picked == 0 then return "|cffffd100Pick the button, and any L1 / L2 / R1 / R2 to hold|r" end
    local spec, region, held = ComposeSpec(c)
    local glyphs = ""
    for _, k in ipairs(c.picked) do
        if not (SPOT[k] and SPOT[k].region) then glyphs = glyphs .. (IF.GlyphText(IF.PAD_KEY[k] or k, 18) or "") .. " " end
    end
    -- (a corner: the touchpad's, and which; with L1 / R1 / L2 / R2 held, that layer)
    local text = spec and B.Text(spec) or ""
    local layer = region and #held > 0 and touch.LayerOf(table.concat(held, "+"))
    if region and (#held == 0 or layer) then
        text = PressText("TOUCH:" .. region .. (layer and (":" .. layer) or "") .. (c.double and ":double" or ""))
    end
    return "|cff9d917aBinding|r   " .. glyphs .. "|cffffd100" .. text .. "|r"
end

function P:ComposeSave()
    local c = self.compose
    local spec, region, held = ComposeSpec(c)
    if not spec then return menu.Toast("Pick a button first (" .. IF.ButtonName("A") .. ")", true) end
    local e, o = c.e, c.o
    if spec == "PAD2" then return menu.Toast(IF.ButtonName("B") .. " alone is the panel's", true) end
    if region then
        local heldStr = #held > 0 and table.concat(held, "+") or nil
        local layer = heldStr and touch.LayerOf(heldStr)
        local def = e.def
        if (heldStr and not layer) or (def and not (def.corner or IF.Actions.IsWindow(def.id))) then
            return menu.Toast((e.name or "It") .. " can't go on that press", true, 3)
        end
        self.compose = nil
        return self:BindCorner(region, e, nil, c.double and true or nil, layer)
    end
    if o.accept and not o.accept(spec) then
        local reject = type(o.reject) == "function" and o.reject(spec) or o.reject
        return menu.Toast(reject or (B.Text(spec) .. " can't be used for this"), true, 3)
    end
    self.compose = nil
    o.onDone(spec, {})
end

function P:ComposePress(name)
    local c = self.compose
    if name == "B" then
        self.compose = nil
    elseif name == "Y" then
        self.compose = nil
        self:Unbind()
    elseif name == "X" then
        self:ComposeSave()
    elseif name == "A" then
        self:ComposePick()
    elseif name == "LEFT" or name == "RIGHT" or name == "UP" or name == "DOWN" then
        self:ComposeMove(name)
    end
    menu.Render()
    return true
end

-- A card onto a key / a click (moved from where it was; taking it from
-- another asks first)
function P:BindKey(e, spec, confirmed)
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    local O = IF.Override
    local text = B.KeyText(spec)
    -- (a rank pinned on another key stays; any plain rank of the spell moves)
    local from = KeyOf(e, true)
    if from == spec then return menu.Toast((e.name or "") .. " is on " .. text .. " already") end
    local names = {}
    for _, def in ipairs(B.KeyBound(spec)) do
        if not (e.def and def.id == e.def.id) then names[#names + 1] = def.label end
    end
    local there = not B.IsClick(spec) and O.KeyAction(spec)
    if there and there ~= e.action then names[#names + 1] = O.ActionLabel(there) or there end
    if #names > 0 and not confirmed then
        return self:Confirm(text .. " runs |cffffffff" .. table.concat(names, ", ") .. "|r.\nReplace it with |cffffffff"
            .. (e.name or "") .. "|r?", function() P:BindKey(e, spec, true) end)
    end
    if e.def then
        B.SetKey(e.def.id, spec)
    else
        if from then O.SetKey(from, nil) end
        O.SetKey(spec, e.action)
    end
    -- (the game's own binding there gives way while ours is on it)
    local game = not B.IsClick(spec) and GetBindingAction and GetBindingAction(spec)
    local over = game and game ~= "" and (_G["BINDING_NAME_" .. game] or game)
    Done((e.name or "") .. ": " .. text .. (from and (" (was " .. B.KeyText(from) .. ")") or "")
        .. (#names > 0 and (", " .. table.concat(names, ", ") .. " unbound") or "")
        .. (over and (" (over the game's " .. over .. ")") or ""), #names > 0)
end

-- Triangle: the card picked off its presses; which "key": off its
-- keyboard / mouse press (none: off its controller one)
function P:Unbind(which)
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    local e = self:Entry()
    local key = KeyOf(e)
    local presses = PressesOf(e)
    -- (asked for, or the only one it has)
    if key and (which == "key" or not presses[1]) then
        if e.def then B.SetKey(e.def.id, nil) else IF.Override.SetKey(key, nil) end
        return Done((e.name or "") .. ": " .. B.KeyText(key) .. " unbound")
    end
    if not presses[1] then return menu.Toast((e and e.name or "It") .. " isn't bound") end
    if e.def then
        B.Assign(e.def.id, nil)
        if e.def.corner or IF.Actions.IsWindow(e.def.id) then
            for _, region in ipairs(touch.REGIONS) do
                if touch.GetSettings().regions[region] == e.def.id then touch.SetAction(region, "none") end
                if touch.GetSettings().doubles[region] == e.def.id then touch.SetDouble(region, "none") end
                for _, layer in ipairs(touch.LAYERS) do
                    if touch.LayerAction(region, layer) == e.def.id then touch.SetLayerAction(region, layer, "none") end
                end
            end
        end
    elseif e.ranks then
        -- (a spell with ranks: each rank's presses, as PressesOf found them;
        -- e.action is one rank only, the others stayed bound)
        for _, r in ipairs(e.ranks) do
            TakeOff("spell:" .. r.id)
            TakeOff(IF.Actions.PinnedRank(r.id))
        end
    else
        TakeOff(e.action)
    end
    Done((e.name or "") .. ": unbound")
end

-- Triangle on an action on a corner: a press clears it, held (0.6 s) turns
-- the corner off / on
local HOLD = 0.6

function P:CornerTriangle(region)
    if self.holding then return end
    local started = GetTime()
    self.holding = region
    self.holdTicker = C_Timer.NewTicker(0.05, function(ticker)
        local held = IsKeyDown and IsKeyDown("PAD4")
        local elapsed = GetTime() - started
        if held and elapsed >= HOLD then
            ticker:Cancel()
            P.holding = nil
            local off = touch.ToggleOff(region)
            Done(touch.REGION_LABELS[region] .. (off and " turned off" or " turned on")
                .. (off and touch.CORNERS[region] and " (its sides take its area)" or ""))
        elseif not held then
            ticker:Cancel()
            P.holding = nil
            if touch.IsBound(touch.GetSettings().regions[region]) then
                touch.SetAction(region, "none")
                Done(touch.REGION_LABELS[region] .. " cleared")
            elseif touch.DoubleOf(region) then
                touch.SetDouble(region, "none")
                Done(touch.REGION_LABELS[region] .. " double tap cleared")
            end
        end
    end)
end

-- Triangle held on a card: its default presses back (def.reset, or def.default
-- and its keyboard press's default); an action has none
function P:ResetDefault()
    if IF.InCombat() then return menu.Toast("Not in combat", true) end
    local e = self:Entry()
    local def = e and e.def
    if not def then return menu.Toast((e and e.name or "It") .. " has no default") end
    if def.reset then
        def.reset()
    else
        B.Assign(def.id, def.default)
    end
    -- (its keyboard / mouse press: its own default again)
    if IF.db.keyBinds then IF.db.keyBinds[def.id] = nil end
    B.ApplyKeys()
    Done((e.name or "") .. ": default binding restored")
end

-- Triangle on a card: a press unbinds it, held (0.6 s) puts its default
-- back
function P:OptionTriangle()
    if self.holding then return end
    local started = GetTime()
    self.holding = true
    self.holdTicker = C_Timer.NewTicker(0.05, function(ticker)
        local held = IsKeyDown and IsKeyDown("PAD4")
        local elapsed = GetTime() - started
        if held and elapsed >= HOLD then
            ticker:Cancel()
            P.holding = nil
            P:ResetDefault()
        elseif not held then
            ticker:Cancel()
            P.holding = nil
            P:Unbind()
        end
    end)
end

---------------------------------------------------------------------------
-- The pad: the cards; Square binds the one picked
---------------------------------------------------------------------------
function P:Press(name)
    if not (name == "LB" or name == "RB" or name == "LT" or name == "RT") then self.listPending = nil end
    -- A confirmation up: Cross replaces, Circle backs out, the rest wait
    if self.popup then
        if name == "A" or name == "B" then self:AnswerPopup(name == "A") end
        if name == "UP" then self:RankStep(-1) elseif name == "DOWN" then self:RankStep(1) end
        return true
    end
    -- Binding with the pad: the drawing's, till Square saves or Circle cancels
    if self.compose then return self:ComposePress(name) end
    -- (Circle closes: the panel's)
    if name == "B" then return false end
    -- Cross on a card: starts its binding (Square no longer does)
    if name == "A" then
        local e = self:Entry()
        if e and not e.header and not KeysOnly() then self:Bind() end
        menu.Render()
        return true
    end
    if name == "X" then return true end
    if name == "Y" then
        if Region() then self:CornerTriangle(Region()) else self:OptionTriangle() end
        return true
    end
    -- Left / right: a spell's rank
    if (name == "LEFT" or name == "RIGHT") and self:RankMove(name == "LEFT" and -1 or 1) then return true end
    -- L1 / R1 / L2 / R2: held, they show their set of presses; let go alone, they change the list
    if name == "LB" or name == "RB" or name == "LT" or name == "RT" then
        self.listPending = name
        return true
    end
    self.listPending = nil
    self.picker:Press(name)
    menu.Render()
    return true
end

function P:Release(name)
    if self.listPending ~= name then return end
    self.listPending = nil
    if self.compose then return end
    if name == "LB" or name == "RB" then name = name == "LB" and "LT" or "RT" end
    self.picker:Press(name)
    menu.Render()
end

-- Popup and compose answer every press, L1 / R1 included
function P:HoldsShoulders()
    return self.popup ~= nil or self.compose ~= nil
end

function P:Help()
    local H = K.H
    if self.popup and self.popup.ranks then
        return { H({ "DPAD" }, "Move"), H({ "A" }, "Choose", "A"), H({ "B" }, "Cancel", "B") }
    end
    if self.popup then return { H({ "A" }, "Replace", "A"), H({ "B" }, "Cancel", "B") } end
    if self.compose then
        return { H({ "DPAD" }, "Move"), H({ "A" }, "Pick", "A"), H({ "X" }, "Save", "X"), H({ "Y" }, "Clear", "Y"),
            H({ "B" }, "Cancel", "B") }
    end
    local hints = { H({ "DPAD" }, "Move"), H({ "LB", "RB" }, "List"), H({ "A" }, "Bind", "A") }
    do
        local e = self:Entry()
        if e and e.ranks and #e.ranks > 1 then hints[#hints + 1] = H({ "DPAD" }, "Rank") end
    end
    if self.key or self.keyed then
        hints[#hints + 1] = H({ "Y" }, Region() and ("Clear / Hold to " .. (touch.IsOff(Region()) and "Turn On" or "Turn Off"))
            or "Unbind / Hold to Reset", "Y")
    end
    hints[#hints + 1] = H({ "RS" }, "List")
    hints[#hints + 1] = H({ "B" }, "Close", "B")
    return hints
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------
local function Tint(t, c, a)
    t:SetVertexColor(c[1], c[2], c[3], a or 1)
end

-- The touchpad's corners: what each runs, the one picked lit
local function RenderCorners(f)
    local settings = touch.GetSettings()
    local on = settings.enabled ~= false
    for _, s in ipairs(SPOTS) do
        local b, region = f.spots[s.key], s.region
        if region then
            local action = settings.regions[region]
            local bound, off = touch.IsBound(action), touch.IsOff(region)
            if bound then K.SetIcon(b.icon, touch.ActionIcon(action) or 134400) end
            b.icon:SetShown(bound)
            b.icon:SetDesaturated(off or not on)
            b.plus:SetShown(not bound and not off)
            local cp = P.compose
            local picked = cp and (s.key == cp.cursor or cp.set[s.key]) or (not cp and s.key == P.key)
            picked = picked and true or false
            b.glow:SetShown(picked)
            Tint(b.glow, KC.focus, 0.9)
            b.ring:SetShown(picked)
            Tint(b.ring, KC.focus)
            if not b.twice then
                b.twice = K.Text(b, 12, KC.dimGold, "OVERLAY")
                b.twice:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
                b.twice:SetText("x2")
            end
            local twice = touch.DoubleOf(region)
            b.twice:SetShown(twice ~= nil)
            if twice and not bound then K.SetIcon(b.icon, touch.ActionIcon(twice) or 134400) b.icon:SetShown(true) end
            b.dot:SetShown(off)
            Tint(b.dot, KC.danger)
            b:SetAlpha((off or not on) and 0.45 or 1)
        end
    end
end

-- The drawing beside the list: the controller's, or (with Immersion, the
-- mouse and keyboard in hand or the Gamepad UI off) the keyboard's. The
-- Gamepad UI off and no Immersion: the list alone, the whole page wide, keys
-- only, no legend (every press has a click), and the panel's messages over
-- the legend's place
function P:Arrange()
    local plain = KeysOnly() and not HasKeyBar()
    if self.arranged == plain and self.keysOnly == KeysOnly() then return end
    self.arranged, self.keysOnly = plain, KeysOnly()
    -- (the cards and their lists again for it)
    if self.picker.def then self:OpenPicker() end
    local f = self.frame
    f.mid:SetShown(not plain)
    self.picker:ClearAllPoints()
    self.picker:SetPoint("TOPLEFT", 8, -8)
    if plain then
        self.picker:SetPoint("BOTTOMRIGHT", -8, 8)
    else
        self.picker:SetPoint("BOTTOMLEFT", 8, 8)
        self.picker:SetWidth(LIST_W)
    end
    self.ShowsToast = not plain
    self.mouseLegend = not KeysOnly()
end

-- The keyboard's twelve keys: what is on each (its icon, red: two things
-- clash there), the card picked's key lit, the layer's chips; over it the
-- key (the one under the mouse, else the card picked's) and what runs there
function P:RenderKeys(e)
    local f = self.frame
    local O = IF.Override
    local key = KeyOf(e)
    -- (a card newly picked: its key's layer)
    local id = e and (e.action or e.name)
    if id ~= self.keysFor then
        self.keysFor = id
        if key then self.mods = SplitKey(key) end
    end
    local prefix = ModPrefix()
    for base, b in pairs(f.keys) do
        local spec = prefix .. base
        b.spec = spec
        local defs, action = B.KeyBound(spec), O.KeyAction(spec)
        local count = #defs + (action and 1 or 0)
        local texture, atlas = B.KeyPicture(spec)
        local icon = texture or atlas
        local picked, hover = key == spec, self.hover == spec
        if icon then K.SetIcon(b.icon, icon) end
        b.icon:SetShown(icon ~= nil)
        b.big:SetShown(icon == nil)
        b.small:SetShown(icon ~= nil)
        b.glow:SetShown(picked or hover)
        Tint(b.glow, KC.focus, picked and 0.9 or 0.45)
        Tint(b.fill, KC.boxBg, 0.95)
        if count > 1 then
            Tint(b.line, KC.danger)
        elseif picked then
            Tint(b.line, KC.focus)
        elseif hover then
            Tint(b.line, KC.cream, 0.9)
        else
            Tint(b.line, KC.info, count > 0 and 1 or 0.5)
        end
        b.dot:SetShown(count > 0)
        Tint(b.dot, count > 1 and KC.danger or KC.slot)
        b.big:SetAlpha(hover and 1 or 0.8)
    end
    for _, c in ipairs(f.chips) do
        local on = self.mods[c.mod] and true or false
        c.box:SetColors(KC.boxBg, 0.95, on and KC.focus or KC.info, on and 1 or 0.55)
        c.text:SetTextColor(unpack(on and KC.cream or KC.help))
    end
    f.record:SetAlpha(e and TakesKey(e) and 1 or 0.4)

    local shown = self.hover or key
    local names = {}
    if shown then
        for _, def in ipairs(B.KeyBound(shown)) do names[#names + 1] = def.label end
        local action = O.KeyAction(shown)
        if action then names[#names + 1] = O.ActionLabel(action) or action end
    end
    f.press:SetText(shown and ("|cff9d917aKey|r   " .. B.KeyText(shown))
        or ("|cff6f6452" .. (e and ((e.name or "") .. ": no key") or "Nothing picked") .. "|r"))
    if shown then
        local clash = #names > 1
        f.runs:SetText("Runs:  " .. (clash and "|cffff7a5c" or "|cffd8ccb0")
            .. (#names > 0 and table.concat(names, ", ") or "nothing") .. "|r")
    else
        f.runs:SetText(e and TakesKey(e) and "Click a key to bind it" or "")
    end
    local toast = menu.toast
    f.msg:SetText(toast and toast.text or "")
    if toast then f.msg:SetTextColor(unpack(toast.color)) end
    f.tip:SetText("")
end

function P:Render()
    local f = self.frame
    if not f then return end
    self:Arrange()
    if not self.picker.def then self:OpenPicker() end
    self.picker:Render()
    self.list = self.picker.list
    -- The card picked: its press lit
    local e = self:Entry()
    -- (another card picked, with the mouse: not selected)
    local id = e and (e.action or e.name)
    if id ~= self.selectedFor then self.selectedFor, self.compose = id, nil end
    self.selAction = e and e.action
    -- The keyboard's drawing in hand, or the controller's
    local keys = KeyView()
    f.art:SetShown(not keys)
    f.kb:SetShown(keys)
    if self.keysShown ~= keys then
        self.keysShown = keys
        self:Layout()
    end
    if keys then
        self.key, self.spec = nil, nil
        self.keyed = KeyOf(e) ~= nil
        self:RenderKeys(e)
        return
    end
    self.keyed = false
    local press = PressesOf(e)[1]
    -- (on another controller a corner, or the View button, isn't drawn)
    local spot = press and SPOT[CornerOf(press) and press or select(2, B.Parse(press))]
    if not (spot and Visible(spot)) then press = nil end
    local region = CornerOf(press)
    if region then
        self.key, self.spec = press, nil
    elseif press then
        local _, pressed = B.Parse(press)
        self.key, self.spec = pressed, press
    else
        self.key, self.spec = nil, nil
    end
    local spec = self.spec
    -- (the buttons held of the press: each ringed)
    local held = {}
    for _, key in ipairs(B.HeldList(spec and B.Parse(spec))) do held[key] = true end
    local bySpec = Snapshot()
    -- The layer held (L1 / L2 / R1 / R2): its set of presses is the one drawn
    local layerList = self.layerList or {}
    local layerHeld = #layerList > 0 and table.concat(layerList, "+") or nil
    for _, k in ipairs(layerList) do held[k] = true end
    -- The icon of what is on each press (a binding's own, an action's)
    local iconOf = {}
    for sp, defs in pairs(bySpec) do
        for _, def in ipairs(defs) do
            if def.kind ~= "action" and def.icon and not iconOf[sp] then iconOf[sp] = def.icon end
        end
    end
    for action, presses in pairs(ActionPresses()) do
        local texture
        if IF.ActionInfo then _, texture = IF.ActionInfo(action) end
        if texture then
            for _, pr in ipairs(presses) do iconOf[pr] = iconOf[pr] or texture end
        end
    end

    -- The buttons: the one picked lit, marks for what is on each
    for _, s in ipairs(SPOTS) do
        local key, b = s.key, f.spots[s.key]
        b:SetShown(Visible(s))
        -- (View under Steam Input: drawn at the Create button, at its size)
        if key == "PADBACK" then
            local x, y, size = Pos(s)
            local scale = size / (s.size or 30)
            b:SetScale(scale)
            b:ClearAllPoints()
            b:SetPoint("CENTER", b:GetParent(), "TOPLEFT", x / scale, -y / scale)
        end
        if not s.region and b:IsShown() then
            b.glyph:Set(IF.PAD_KEY[key] or key)
            local any, clash = false, false
            for sp, defs in pairs(bySpec) do
                local h, pressed = B.Parse(sp)
                -- (only the set of the layer held: none held, the bare presses)
                if pressed == key and h == layerHeld then
                    any = true
                    clash = clash or Clashes(defs, sp)
                end
            end
            local cp = self.compose
            local picked = cp and (key == cp.cursor or cp.set[key]) or (not cp and key == self.key)
            b.glow:SetShown(picked and true or false)
            Tint(b.glow, KC.focus, 0.9)
            local ring = picked or held[key]
            b.ring:SetShown(ring and true or false)
            if picked then
                Tint(b.ring, KC.focus)
            elseif held[key] then
                Tint(b.ring, KC.dimGold, 0.8)
            else
                Tint(b.ring, KC.info)
            end
            b.dot:SetShown(any)
            Tint(b.dot, clash and KC.danger or KC.slot)
            b.glyph:SetAlpha((picked or any) and 1 or 0.7)
            local icon = iconOf[B.SpecOf(layerList, key)]
            if icon then K.SetIcon(b.icon, icon) end
            b.icon:SetShown(icon ~= nil)
            b.glyph:SetShown(icon == nil)
            -- (red lock: not the card's to take, the game owns it)
            local blocked = false
            -- (not on the shoulders and triggers: they only hold; Save says no when it can't go)
            if e and not e.header and not HOLDKEY[key] then
                local sp = B.SpecOf(layerList, key)
                if B.GameOwns(sp) then
                    blocked = true
                elseif e.def then
                    blocked = not e.def.accepts(sp)
                else
                    blocked = not B.ActionFits(sp)
                end
            end
            b.block:SetShown(blocked)
            if blocked then b.glyph:SetAlpha(0.5) b.icon:SetAlpha(0.5) else b.icon:SetAlpha(1) end
        end
    end
    if HasTouchpad() then RenderCorners(f) end

    -- Over the drawing: the press; under it, what runs on it (red: two
    -- things clash there)
    local live = self.compose and self:ComposeLive()
        or IF.Recorder and IF.Recorder.IsActive() and IF.Recorder.Inline() and IF.Recorder.LiveText()
    -- (the game's cursor on the button the pad is on, while binding)
    local cp = self.compose
    if cp and f.spots[cp.cursor] and f.spots[cp.cursor]:IsShown() then
        if not f.cursor then
            f.cursor = IF.Focus.Cursor(f.art)
            f.cursor:SetFrameStrata("TOOLTIP")
            f.cursor:SetFrameLevel(60)
        end
        if f.cursor.pointed ~= cp.cursor or not f.cursor:IsShown() then
            f.cursor.pointed = cp.cursor
            f.cursor:Point(f.spots[cp.cursor])
        end
    elseif f.cursor then
        f.cursor.pointed = nil
        f.cursor:Hide()
    end
    if live then
        f.press:SetText(live)
        f.runs:SetText("")
        self:RenderTip(e, press)
        return
    end
    f.press:SetText(press and ("|cff9d917aPress|r   " .. PressText(press, 18))
        or ("|cff6f6452" .. (e and ((e.name or "") .. ": not bound") or "Nothing picked") .. "|r"))
    local runs = ""
    if spec then
        local names = {}
        for _, def in ipairs(B.Bound(spec)) do names[#names + 1] = def.label end
        local color = B.Clashing(spec) and "|cffff7a5c" or "|cffd8ccb0"
        runs = "Runs:  " .. color .. table.concat(names, ", ") .. "|r"
        -- (the game's autorun, on L3 alone until the Autorun action moves it: it runs held with a
        -- shoulder or a trigger too)
        local held, pressed, double = B.Parse(spec)
        if pressed == "PADLSTICK" and not double and IF.Override.AutorunOnL3() then
            if held then
                runs = runs .. "  |cffff7a5c+ Autorun (game): move it with the Autorun action|r"
            elseif #names == 0 then
                runs = "Runs:  |cffd8ccb0Autorun (game)|r"
            end
        end
    end
    f.runs:SetText(runs)
    local toast = menu.toast
    f.msg:SetText(toast and toast.text or "")
    if toast then f.msg:SetTextColor(unpack(toast.color)) end

    -- Under the drawing: how to bind the card picked, its rank to change
    f.art:SetAlpha(1)
    self:RenderTip(e, press)
end

function P:RenderTip(e, press)
    local f, lines = self.frame, {}
    local rec = self.compose or IF.Recorder and IF.Recorder.IsActive() and IF.Recorder.Inline()
    if self.compose then
        lines[#lines + 1] = IF.GlyphText("A", 18) .. " pick   " .. IF.GlyphText("X", 18) .. " save   "
            .. IF.GlyphText("Y", 18) .. " clear   " .. IF.GlyphText("B", 18) .. " cancel"
    end
    if e and not rec then
        if e.ranks and #e.ranks > 1 then
            local i, list = self:RankIndex(e)
            lines[#lines + 1] = "|cff9d917a" .. IF.GlyphText("DPAD_LR", 20)
                .. " Rank|r  |cffffd100" .. list[i].rank .. "|r"
        end
        if not press then
            lines[#lines + 1] = "Press " .. IF.GlyphText("A", 20) .. " " .. IF.ButtonName("A") .. " to start binding"
        end
    end
    f.tip:SetText(table.concat(lines, "\n"))
end

---------------------------------------------------------------------------
-- The Bindings tab, the first
---------------------------------------------------------------------------
menu.AddTab({ key = "bindings", label = "Bindings", icon = IF.TEX .. "ic_mod_controller", order = 10, page = P })

-- The panel kept the touchpad click while it was open; give it back
hooksecurefunc(menu, "Close", function()
    if P.popup then P:AnswerPopup(false) end
    if not IF.InCombat() then touch.Apply() end
end)
