-- Our windows' gamepad focus, as the game's own windows show and pass it
-- (Blizzard_SharedXMLBase FocusEffects.lua, Blizzard_GamepadSharedUtility
-- FrameControlsManager.lua):
--
-- * The glow: the window's own FrameGlow (DefaultPanelFlatTemplate and
--   PortraitFrameTemplate have it, laid out for the template, in the focus
--   colour and opacity of the game's controller options), shown while the
--   window has the pad. Never a copy of its atlas: the game's is drawn
--   untinted until those options change, a copy never looks the same.
-- * L2 / R2: the game's windows' row (the frame manager's shownFrames, left
--   to right; L2 the previous, R2 the next). Ours takes its place in it by
--   where it sits on screen. The pad goes to the game's window that still
--   has the game's focus (the one it was opened from: the game can't be
--   handed another without taint) by L2 when that's on our left, R2 on our
--   right; and comes back by the other trigger, pressed on that window or
--   the next one along towards ours (the game has none that way for it:
--   watched, not taken).
-- * While ours has the pad, the game's focus (its cursor, the focused
--   window's glow and legend) is dimmed, so only ours shows.
--
-- The manager is only read: its Focus* calls from addon code taint the
-- game's window closing (SetPreferredGamepadInteractTarget).
local _, IF = ...

local F = {}
IF.Focus = F

function F.Manager()
    return _G.GamepadMode and GamepadMode.FrameControlsManager or nil
end

-- What a game frame says of itself, nil when the game keeps it from addons (its frames in an
-- instance): comparing or counting with it errors, so everything read here goes through this
local function Known(v)
    if IF.Secret(v) then return nil end
    return v
end

local function Shown(f)
    return f and f.IsShown and Known(f:IsShown()) and f.GetCenter and Known((f:GetCenter())) and f or nil
end
F.Shown = Shown

-- The window's own focus glow, on or off (only with the pad in hand:
-- IF.Input; put back as it changes)
local glows = setmetatable({}, { __mode = "k" })

function F.Glow(win, on)
    local glow = win and win.FrameGlow
    if not glow then return end
    glows[win] = on and true or false
    glow:SetShown(glows[win] and IF.Input.Pad())
end

-- (screen x of a window's centre, in UIParent's units)
local function CenterX(f)
    local x = f:GetCenter()
    return x * f:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function InRow(f)
    local m = F.Manager()
    for _, g in ipairs(m and m.shownFrames or {}) do
        if g == f then return true end
    end
    return false
end

---------------------------------------------------------------------------
-- A game frame faded out: F.Fade(region, hide, alpha). Never by its alpha: a
-- property of the game's frames set from addon code taints them (closing
-- the game's tracker after it gets SetPreferredGamepadInteractTarget
-- forbidden). An alpha animation of ours, aimed at it, draws it at 0
-- instead (or at alpha, 0 to 1: dimmed); its own alpha untouched.
---------------------------------------------------------------------------
local fader = CreateFrame("Frame")
local fades = {}

function F.Fade(region, hide, alpha)
    if not (region and region.GetObjectType) then return end
    alpha = alpha or 0
    local group = fades[region]
    if not group then
        if not hide then return end
        local ok
        ok, group = pcall(function()
            local g = fader:CreateAnimationGroup()
            g:CreateAnimation("Alpha"):SetTarget(region)
            return g
        end)
        if not ok or not group then
            group = region:CreateAnimationGroup()
            group:CreateAnimation("Alpha")
        end
        local a = group:GetAnimations()
        a:SetDuration(3600)
        group:SetLooping("REPEAT")
        fades[region] = group
    end
    if hide and group.alpha ~= alpha then
        group:Stop()
        local a = group:GetAnimations()
        a:SetFromAlpha(alpha)
        a:SetToAlpha(alpha)
        group.alpha = alpha
    end
    if hide and not group:IsPlaying() then
        group:Play()
    elseif not hide and group:IsPlaying() then
        group:Stop()
    end
end

-- A game frame fading in (0 to 1 over `duration`, its own alpha untouched): the same alpha
-- animation of ours aimed at it, played again each call
local ins = {}
function F.FadeIn(region, duration)
    if not (region and region.GetObjectType) then return end
    local group = ins[region]
    if not group then
        local ok
        ok, group = pcall(function()
            local g = fader:CreateAnimationGroup()
            local a = g:CreateAnimation("Alpha")
            a:SetTarget(region)
            a:SetFromAlpha(0)
            a:SetToAlpha(1)
            a:SetSmoothing("OUT")
            return g
        end)
        if not ok or not group then return end
        ins[region] = group
    end
    group:GetAnimations():SetDuration(duration or 0.2)
    group:Stop()
    group:Play()
end

-- A fade played again, so ours is the newest alpha animation on the frame: one of the game's own
-- (its cast bar's FadeOutAnim, a flash) started on it after ours takes the alpha over till it ends
function F.Refade(region)
    local group = fades[region]
    if group and group:IsPlaying() then
        group:Stop()
        group:Play()
    end
end

---------------------------------------------------------------------------
-- Escape closes a window of ours: F.EscapeClose(frame). Never by UISpecialFrames: the game's
-- CloseSpecialWindows (Escape, the pad's B) reads the globals named there, which runs it tainted,
-- and the ClearTarget / SpellStopCasting / SpellStopTargeting that follow in the same press are
-- forbidden (ADDON_ACTION_FORBIDDEN, looping). An override binding of ESCAPE on the window,
-- while it is shown, to a button of ours that hides it.
---------------------------------------------------------------------------
local escapes = {}

function F.EscapeClose(frame)
    if not (frame and frame.HookScript) or escapes[frame] then return end
    local button = CreateFrame("Button", (frame:GetName() or tostring(frame):gsub("%W", "")) .. "EscapeButton", UIParent)
    button:RegisterForClicks("AnyUp")
    button:SetScript("OnClick", function() frame:Hide() end)
    escapes[frame] = button
    local function Bind()
        if IF.InCombat() then return end
        ClearOverrideBindings(frame)
        if frame:IsShown() then SetOverrideBindingClick(frame, true, "ESCAPE", button:GetName()) end
    end
    frame:HookScript("OnShow", Bind)
    frame:HookScript("OnHide", Bind)
    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", Bind)
    if frame:IsShown() then Bind() end
end

-- Faded now? (and the alpha it's drawn at): for probes
function F.Faded(region)
    local group = fades[region]
    return group ~= nil and group:IsPlaying(), group and group.alpha
end

---------------------------------------------------------------------------
-- The game's focus dimmed while ours has the pad. Each owner (one of our
-- windows) keeps what it dimmed, and puts it back.
---------------------------------------------------------------------------
local dims = {}

local function Dim(list, f)
    -- (its alpha unknown: dimmed too)
    if f and f.GetAlpha and (Known(f:GetAlpha()) or 1) > 0 then
        list[#list + 1] = f
        F.Fade(f, true)
    end
end

-- A game window's glow and legend
local function DimWindow(list, f)
    if not f then return end
    local ok, root = pcall(function() return f.GetFocusFrameRoot and f:GetFocusFrameRoot() end)
    root = ok and root or f
    Dim(list, root.FrameGlow)
    if root ~= f then Dim(list, f.FrameGlow) end
    for _, w in ipairs({ f, root }) do
        for _, child in ipairs({ w:GetChildren() }) do
            local name = child.GetName and Known(child:GetName())
            if name and name:find("inputLegend$") and Known(child:IsShown()) then Dim(list, child) end
        end
    end
end

-- hide: dim the game's cursor, its focused window, the bags and the loot
-- window, and extra (more game windows); else put them back. Only with
-- the pad in hand (the mouse shows no focus to dim)
local dimmed = {}

function F.DimNative(owner, hide, extra)
    local list = dims[owner] or {}
    dims[owner] = list
    dimmed[owner] = hide and { extra = extra } or nil
    -- (what was dimmed before back first: another window may be focused now)
    for _, f in ipairs(list) do F.Fade(f, false) end
    wipe(list)
    if not (hide and IF.Input.Pad()) then return end
    local nav = _G.SmartNavigation
    Dim(list, nav and nav.Pointer)
    local m = F.Manager()
    DimWindow(list, m and m.focusedFrame)
    DimWindow(list, _G.ContainerFrameCombinedBags)
    DimWindow(list, _G.LootFrame)
    for i = 1, NUM_CONTAINER_FRAMES or 13 do DimWindow(list, _G["ContainerFrame" .. i]) end
    for _, f in ipairs(extra or {}) do DimWindow(list, f) end
end

-- The input changed: the glows and the game's focus as it wants them
IF.Input.OnChange(function()
    for win, on in pairs(glows) do F.Glow(win, on) end
    for owner, d in pairs(dimmed) do F.DimNative(owner, true, d.extra) end
end)

---------------------------------------------------------------------------
-- The switch between one of our windows and the game's: F.Switch(win, opts)
--   opts.other():  one of ours (not in the game's row) the pad goes to
--                  when it's up; else the game's focused window, else the
--                  last in its row
--   opts.label(f): its legend label (default: its jump hint label, else
--                  the game's Previous / Next)
--   opts.onChange(focus): after the pad moved ("ours" / "game")
-- sw.focus: "ours" or "game"; sw:Behind() -> label, key ("LT" / "RT");
-- sw:Press(key): a trigger pressed on ours (true: handled);
-- sw:Update(): from ours' OnUpdate; sw:Set(focus); sw:Take(): on opening ours
-- With several of ours up (other addons' windows through AddonWindows.lua), one holds
-- the pad at a time: the last one opened, or the one L2 / R2 moved it to; the others
-- get it back as it closes. A switch whose other is another of ours watches only
-- while that one holds it. F.Holding(except): the one holding it;
-- F.GameWindow(except): the game's window the pad goes to.
---------------------------------------------------------------------------
local Switch = {}
Switch.__index = Switch
-- (every switch, to tell which of ours holds the pad)
local switches = setmetatable({}, { __mode = "k" })

function F.Switch(win, opts)
    local sw = setmetatable({ win = win, opts = opts or {}, focus = "ours",
        held = { LT = true, RT = true } }, Switch)
    switches[sw] = true
    return sw
end

-- The window of ours holding the pad (shown, its switch on "ours"), other than except, or nil
function F.Holding(except)
    for sw in pairs(switches) do
        if sw.win ~= except and sw.focus == "ours" and Shown(sw.win) then return sw.win end
    end
    return nil
end

local function Switched(f)
    for sw in pairs(switches) do
        if sw.win == f then return true end
    end
    return false
end

-- The game's window the pad goes to from ours: its focused one, else the last in its row (never except)
function F.GameWindow(except)
    local m = F.Manager()
    local focused = m and Shown(m.focusedFrame)
    if focused and focused ~= except and InRow(focused) then return focused end
    local frames = m and m.shownFrames
    local last = frames and Shown(frames[#frames])
    return last ~= except and last or nil
end

function Switch:Other()
    -- (one of ours opened over this one: set before it shows, so not checked shown; Update drops it)
    if self.front then return self.front end
    local mine = self.opts.other and Shown(self.opts.other())
    if mine then return mine end
    -- (one of ours that let go to this one)
    for sw in pairs(switches) do
        if sw.front == self.win and Shown(sw.win) then return sw.win end
    end
    return F.GameWindow(self.win)
end

function Switch:LeftOfUs(f)
    return Shown(self.win) and CenterX(f) < CenterX(self.win) or false
end

function Switch:Behind()
    local f = self:Other()
    if not f then return nil end
    local key = self:LeftOfUs(f) and "LT" or "RT"
    local label = self.opts.label and self.opts.label(f)
    local get = not label and f.GetJumpHintLabel
    if get then
        local ok, l = pcall(get, f)
        label = ok and l or nil
    end
    if not label then label = key == "LT" and (_G.PREVIOUS or "Previous") or (_G.NEXT or "Next") end
    return label, key
end

-- The legend's entry for it ({ button, key, label }), or nil; the same table
-- while it stays the same (legends ask every frame)
function Switch:Hint()
    local label, key = self:Behind()
    if not label then return nil end
    local hint = self.hint
    if not (hint and hint[2] == key and hint[3] == label) then
        hint = { key == "LT" and "PADLTRIGGER" or "PADRTRIGGER", key, label, pad = true }
        self.hint = hint
    end
    return hint
end

-- (ours took the pad: every other of ours holding it lets go to it, the last one opened wins)
local function TakeFrom(self)
    self.front = nil
    for sw in pairs(switches) do
        if sw ~= self and sw.focus == "ours" and Shown(sw.win) then
            sw.front = self.win
            sw:Set("game")
        end
    end
end

function Switch:Set(focus)
    if focus == self.focus or IF.InCombat() then return end
    if focus == "game" and not self:Other() then return end
    self.focus = focus
    self.held.LT, self.held.RT = true, true
    self.before = nil
    if focus == "ours" then TakeFrom(self) end
    if self.opts.onChange then self.opts.onChange(focus) end
    -- (handed to another of ours: that one has it)
    local to = focus == "game" and self:Other()
    for sw in pairs(switches) do
        if to and sw.win == to then
            self.front = to
            sw:Set("ours")
        end
    end
end

-- Opening ours: it has the pad (set up by its opener, no onChange), taken from any other of ours
function Switch:Take()
    self.focus = "ours"
    TakeFrom(self)
end

function Switch:Press(key)
    local _, toward = self:Behind()
    if not toward or key ~= toward then return false end
    self:Set("game")
    return true
end

-- Whether f is the game's window next to ours on its side (nothing of the
-- game's row between them)
function Switch:NextToUs(f)
    if not (Shown(f) and Shown(self.win)) then return false end
    local m = F.Manager()
    local ux, fx = CenterX(self.win), CenterX(f)
    for _, g in ipairs(m and m.shownFrames or {}) do
        if g ~= f and g ~= self.win and Shown(g) then
            local gx = CenterX(g)
            if (gx > fx and gx < ux) or (gx < fx and gx > ux) then return false end
        end
    end
    return true
end

local TRIGGERS = { LT = "PADLTRIGGER", RT = "PADRTRIGGER" }

function Switch:Update()
    if self.focus ~= "game" then return end
    -- (the one of ours opened over this one closed: the pad back here, unless another of ours has it)
    if self.front and not Shown(self.front) then
        self.front = F.Holding(self.win)
        if not self.front then return self:Set("ours") end
    end
    -- (no window left to have the pad: back to ours)
    local other = self:Other()
    if not other then return self:Set("ours") end
    local mine = not InRow(other)
    -- (several of ours with a switch: the pad is on the one holding it, or on the
    -- game's when none does; only a trigger pressed there counts)
    local holder = F.Holding(self.win)
    local idle = (holder or (mine and Switched(other))) and other ~= holder
    local m = F.Manager()
    -- (the window that had the pad when the trigger went down: the game
    -- moves its focus on the same press)
    local was = self.before
    self.before = m and m.isUIFocused and Shown(m.focusedFrame) or nil
    for key, button in pairs(TRIGGERS) do
        local down = IsKeyDown and IsKeyDown(button) or false
        local fresh = down and not self.held[key] and not IF.InCombat() and not idle
        self.held[key] = down
        if fresh then
            local from = mine and other or was
            -- (towards ours: L2 from a window on its right, R2 from one on its left)
            local towards = from and (key == "LT") == not self:LeftOfUs(from)
            if towards and (mine or self:NextToUs(from)) then return self:Set("ours") end
        end
    end
end

---------------------------------------------------------------------------
-- Where a side window of ours sits: as the game's own panels
-- (UIParentPanelManager.lua), along the top. Nothing open: the first
-- panel's place (the Professions window's: "left", xoffset 35); the game's
-- windows open (Professions, Character...) or ours along the top: beside
-- the last of them, the game's spacing between. Worked out the same way
-- rather than handed to the game's panel manager (an addon's panel there
-- taints it), and again as windows come and go.
--   F.Dock(win, opts?): placed so while shown (ours opened earlier first);
--     opts.beside() -> frames: beside those instead while any is shown (the
--     bags, the loot window: on the side with room, tops level)
--     opts.below() -> frame: under it while shown, if there's room (Add Task)
--   F.AlongTop(win): ours placed otherwise but counted (the auction window)
---------------------------------------------------------------------------
local PANEL_X, BOTTOM_CLAMP, MIN_Y = 35, 140, -10
local MAX_HANG = 400       -- the most a window's side parts reach past it
local SLOTS = { "left", "center", "right", "doublewide" }
-- (not along the top: the bags, the loot window)
local NOT_ALONG_TOP = { ContainerFrameCombinedBags = true, LootFrame = true }

local docked, alongTop = {}, {}
local shownOrder = 0

local function Layout(name, default)
    local layout = _G.UIPanelLayoutFrame
    return tonumber(layout and layout:GetAttribute(name)) or default
end

-- A window's right edge as the game lays it out (UIParent's units): with
-- its extra width (Character's side tabs) and what hangs off its right side
-- (a stats pane)
local function RightEdge(f)
    local ui = UIParent:GetEffectiveScale()
    local left, r = Known(f:GetLeft()) or 0, Known(f:GetRight()) or 0
    local own = r
    local ok, w = pcall(function() return GetUIPanelWidth and GetUIPanelWidth(f) end)
    if ok and type(w) == "number" and (Known(w) or 0) > 0 then r = math.max(r, left + w / f:GetScale()) end
    local extra = f.GetAttribute and tonumber(f:GetAttribute("UIPanelLayout-extraWidth"))
    if extra and extra > 0 then r = math.max(r, own + extra / f:GetScale()) end
    for _, c in ipairs({ f:GetChildren() }) do
        local up = Known(c:IsShown())
        local cl, cr = up and Known(c:GetLeft()), up and Known(c:GetRight())
        if cl and cr and cl >= left and cl <= r + 8 and cr > r and cr - r < MAX_HANG
            and (Known(c:GetHeight()) or 0) > 40 and c:GetEffectiveScale() == f:GetEffectiveScale() then
            r = cr
        end
    end
    return r * f:GetEffectiveScale() / ui
end

-- Is any window open: the game's panels and gamepad window row, the bags, loot, or one of ours
function F.AnyOpen()
    local function up(f)
        return f and f.IsShown and Known(f:IsShown()) and f ~= UIParent
    end
    for _, slot in ipairs(SLOTS) do
        if up(GetUIPanel and GetUIPanel(slot)) then return true end
    end
    local m = F.Manager()
    for _, f in ipairs(m and m.shownFrames or {}) do
        if up(f) then return true end
    end
    for f in pairs(docked) do
        if up(f) then return true end
    end
    for f in pairs(alongTop) do
        if up(f) then return true end
    end
    for i = 1, 13 do
        if up(_G["ContainerFrame" .. i]) then return true end
    end
    return up(_G.LootFrame) or up(_G.GamepadRadial)
end

-- The right edge of what's open along the top before win, or nil
local function TakenRight(win)
    local right
    local seen = {}
    local function edge(f)
        if not (f and f ~= win and not seen[f] and Shown(f)) then return end
        seen[f] = true
        local name = f.GetName and f:GetName() or ""
        if NOT_ALONG_TOP[name] or name:find("^ContainerFrame%d") then return end
        right = math.max(right or 0, RightEdge(f))
    end
    for _, slot in ipairs(SLOTS) do edge(GetUIPanel and GetUIPanel(slot)) end
    local m = F.Manager()
    for _, f in ipairs(m and m.shownFrames or {}) do edge(f) end
    for f in pairs(alongTop) do edge(f) end
    -- (the window placed under win, opened after it: right of that one when win has no room under)
    local under = docked[win] and docked[win].below and docked[win].below()
    if under then edge(under) end
    local mine = docked[win] and docked[win].order or math.huge
    for f, d in pairs(docked) do
        if d.order and d.order < mine and not (d.below and d.below() == win) then edge(f) end
    end
    return right
end

-- The box of the shown frames (UIParent's units): left, right, top, or nil
local function Box(frames)
    local ui = UIParent:GetEffectiveScale()
    local left, right, top
    for _, f in ipairs(frames or {}) do
        if Shown(f) then
            local k = f:GetEffectiveScale() / ui
            left = math.min(left or math.huge, f:GetLeft() * k)
            right = math.max(right or 0, f:GetRight() * k)
            top = math.max(top or 0, f:GetTop() * k)
        end
    end
    return left, right, top
end

-- Where beside the box: the side with room (the left of the bags, the
-- right of a window on the left), tops level
local BESIDE_GAP = 10
local function Beside(win, left, right, top)
    local w = win:GetWidth() * win:GetScale()
    -- (its full width: side tabs hanging off its right side too)
    if win:GetRight() then
        w = w + RightEdge(win) - win:GetRight() * win:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end
    local screen = UIParent:GetWidth() or 0
    local x
    if (left + right) / 2 > screen / 2 then
        x = left - BESIDE_GAP - w
        if x < 0 then x = right + BESIDE_GAP end
    else
        x = right + BESIDE_GAP
        if x + w > screen then x = left - BESIDE_GAP - w end
    end
    return math.max(0, math.min(x, screen - w)), top - (UIParent:GetTop() or 0)
end

-- Under the frame: its left edge, BESIDE_GAP below its bottom, if the window
-- then keeps UNDER_MIN above the screen's bottom; else nil
local UNDER_MIN = 50
local function Under(win, below)
    if not Shown(below) then return end
    local ui = UIParent:GetEffectiveScale()
    local k = below:GetEffectiveScale() / ui
    local top = UIParent:GetTop() or 0
    local y = below:GetBottom() * k - BESIDE_GAP - top
    if top + y - win:GetHeight() * win:GetScale() < (UIParent:GetBottom() or 0) + UNDER_MIN then return end
    return below:GetLeft() * k, y
end

function F.Place(win)
    local d = docked[win]
    if not d then return end
    local scale = win:GetScale()
    local x, y = Under(win, d.below and d.below())
    if not x then
        local left, right, top = Box(d.beside and d.beside())
        if left then
            x, y = Beside(win, left, right, top)
        else
            local taken = TakenRight(win)
            x = taken and (taken + Layout("PANEl_SPACING_X", 32)) or (Layout("LEFT_OFFSET", 16) + PANEL_X)
            -- (no room past them: as far right as it fits)
            x = math.min(x, (UIParent:GetWidth() or x) - win:GetWidth() * scale)
            y = Layout("TOP_OFFSET", -116)
        end
        local bottom = (UIParent:GetTop() or 0) + y - win:GetHeight() * scale
        if bottom < BOTTOM_CLAMP then y = y + (BOTTOM_CLAMP - bottom) end
    end
    y = math.min(y, MIN_Y)
    if d.at and math.abs(d.at[1] - x) < 0.5 and math.abs(d.at[2] - y) < 0.5 then return end
    d.at = { x, y }
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x / scale, y / scale)
end

function F.AlongTop(win)
    alongTop[win] = true
end

-- (again as windows come and go: every docked window shown, a few times a second)
local driver = CreateFrame("Frame")
local nextPlace = 0
driver:SetScript("OnUpdate", function()
    local now = GetTime()
    if now < nextPlace then return end
    nextPlace = now + 0.2
    for f, d in pairs(docked) do
        if d.order and f:IsShown() then F.Place(f) end
    end
end)

function F.Dock(win, opts)
    if docked[win] then return end
    docked[win] = { beside = opts and opts.beside, below = opts and opts.below }
    win:HookScript("OnShow", function()
        local d = docked[win]
        shownOrder = shownOrder + 1
        d.order, d.at = shownOrder, nil
        F.Place(win)
    end)
    win:HookScript("OnHide", function()
        local d = docked[win]
        d.order, d.at = nil, nil
    end)
    if win:IsShown() then
        shownOrder = shownOrder + 1
        docked[win].order = shownOrder
    end
end

-- Is a window of ours up: one docked and shown, or one holding the pad
function F.OursOpen()
    for f in pairs(docked) do
        if f:IsShown() then return true end
    end
    return next(dimmed) ~= nil
end

---------------------------------------------------------------------------
-- The focus indicator: the game's gamepad cursor (SmartNavigation's
-- Pointer: its large arrow, in GAMEPAD_SMARTNAV_CURSOR_COLOR, left of what
-- the pad is on), copied from the live one where it's there: its atlas, its
-- size on screen, its animation, its offset from the button.
--   F.CursorTexture(tex): tex made the game's cursor (sized as it's shown)
--   F.Cursor(parent) -> cur: cur:Point(target) beside target; cur:Hide()
-- It shows only where the pad is: in a window of ours with its focus glow on
---------------------------------------------------------------------------
local CURSOR_ATLAS, CURSOR_W, CURSOR_H, CURSOR_SCALE = "gamepad-largecursor", 42, 70, 0.8

local function NativeCursor()
    local nav = _G.SmartNavigation
    local icon = nav and nav.Pointer and nav.Pointer.Icon
    return icon and icon.Cursor or nil, nav
end

local function CursorColor(tex)
    local c = _G.GAMEPAD_SMARTNAV_CURSOR_COLOR
    if c and c.GetRGBA then tex:SetVertexColor(c:GetRGBA()) else tex:SetVertexColor(1, 0.82, 0.2) end
end

-- Its size: the game's on screen, in tex's units
local function CursorSize(tex)
    local native = NativeCursor()
    local w, h = native and tonumber(native:GetWidth()), native and tonumber(native:GetHeight())
    local ns, ts = native and tonumber(native:GetEffectiveScale()), tonumber(tex:GetEffectiveScale())
    if w and h and ns and ts and w > 0 and h > 0 then
        local k = ns / math.max(0.01, ts) * (tex.sizeMul or 1)
        tex:SetSize(w * k, h * k)
    else
        local m = tex.sizeMul or 1
        tex:SetSize(CURSOR_W * CURSOR_SCALE * m, CURSOR_H * CURSOR_SCALE * m)
    end
end

-- Its animation: the game's (IntroAnim) copied, else a slow bob towards
-- what it points at
local function CursorAnim(tex)
    local _, nav = NativeCursor()
    local intro = nav and nav.Pointer and nav.Pointer.IntroAnim
    local group = tex:CreateAnimationGroup()
    local copied = false
    if intro and intro.GetAnimations then
        group:SetLooping(intro:GetLooping() or "NONE")
        for _, a in ipairs({ intro:GetAnimations() }) do
            local kind = a:GetObjectType()
            local ok, b = pcall(group.CreateAnimation, group, kind)
            if ok and b then
                copied = true
                b:SetDuration(a:GetDuration())
                b:SetOrder(a:GetOrder())
                if a.GetSmoothing then b:SetSmoothing(a:GetSmoothing()) end
                if a.GetStartDelay then b:SetStartDelay(a:GetStartDelay()) end
                if kind == "Translation" then b:SetOffset(a:GetOffset())
                elseif kind == "Alpha" then b:SetFromAlpha(a:GetFromAlpha()); b:SetToAlpha(a:GetToAlpha())
                elseif kind == "Scale" then b:SetScaleFrom(a:GetScaleFrom()); b:SetScaleTo(a:GetScaleTo())
                end
            end
        end
    end
    if not copied then
        group:SetLooping("REPEAT")
        for i, dx in ipairs({ 4, -4 }) do
            local t = group:CreateAnimation("Translation")
            t:SetOffset(dx, 0)
            t:SetDuration(0.8)
            t:SetSmoothing("IN_OUT")
            t:SetOrder(i)
        end
    end
    return group
end

function F.CursorTexture(tex)
    local native = NativeCursor()
    local atlas = native and native.GetAtlas and native:GetAtlas()
    if not (IF.HasAtlas and IF.HasAtlas(atlas or CURSOR_ATLAS)) then atlas = nil end
    if atlas or (IF.HasAtlas and IF.HasAtlas(CURSOR_ATLAS)) then
        tex:SetAtlas(atlas or CURSOR_ATLAS)
    else
        tex:SetTexture("Interface\\AddOns\\ImprovedForever\\textures\\ic_tri")
        tex:SetRotation(math.pi / 2)
    end
    CursorColor(tex)
    CursorSize(tex)
    local anim = CursorAnim(tex)
    tex.cursorAnim = anim
    -- (sized and lit again each time it shows: the game's may have changed)
    return tex
end

-- The top window of ours a frame is in
local function TopWindow(f)
    while f and f.GetParent and f:GetParent() and f:GetParent() ~= UIParent do f = f:GetParent() end
    return f
end

function F.Cursor(parent)
    local cur = CreateFrame("Frame", nil, parent)
    cur:SetSize(10, 10)
    cur:SetFrameLevel(parent:GetFrameLevel() + 6)
    local arrow = cur:CreateTexture(nil, "OVERLAY", nil, 2)
    arrow:SetPoint("RIGHT", cur, "RIGHT", 0, 0)
    F.CursorTexture(arrow)
    cur.arrow = arrow
    cur:Hide()
    cur:SetScript("OnShow", function()
        CursorColor(arrow)
        CursorSize(arrow)
        arrow.cursorAnim:Play()
    end)
    cur:SetScript("OnHide", function()
        arrow.cursorAnim:Stop()
    end)
    -- (only where the pad is: its window glowing, when it has a glow; and
    -- only with the pad in hand. cur.window: the window it's in, when that
    -- isn't its top frame)
    cur:SetScript("OnUpdate", function(self)
        local win = self.window or TopWindow(self)
        local glow = win and win.FrameGlow
        self:SetAlpha(((glow and not glow:IsShown()) or not IF.Input.Pad()) and 0 or 1)
    end)
    function cur:Point(target, dx, dy)
        local _, nav = NativeCursor()
        self:ClearAllPoints()
        self:SetPoint("RIGHT", target, "LEFT", dx or (nav and nav.cursorOffsetX) or 0, dy or (nav and nav.cursorOffsetY) or 0)
        self:Show()
    end
    return cur
end
