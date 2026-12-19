-- The configuration panel's parts, adapted from Easy Controller - Forever's
-- ConfigKit (moust4ki, MIT License, see LICENSE-EasyController.md):
-- its colours and type, rounded boxes, gamepad glyphs, the help bar's hints,
-- the detail panel and buttons. Menu.lua builds the window out of them.
local _, IF = ...

local K = {}
IF.ConfigKit = K

local TEX = "Interface\\AddOns\\ImprovedForever\\textures\\"
-- (Friz Quadrata has Latin letters only: a Russian, Korean or Chinese client gets the game's own
-- font, else translated names are rows of empty squares: issue #12)
local LOCALE = GetLocale()
local FONT = (LOCALE == "ruRU" or LOCALE == "koKR" or LOCALE == "zhCN" or LOCALE == "zhTW")
    and STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
K.FONT = FONT
K.TEX = TEX

local function hex(h)
    return { tonumber(h:sub(1, 2), 16) / 255, tonumber(h:sub(3, 4), 16) / 255, tonumber(h:sub(5, 6), 16) / 255 }
end

K.C = {
    title = hex("F2C43C"), focus = hex("FFD24A"), dimGold = hex("C9A25A"), focusText = hex("FFF3D0"),
    cream = hex("EFE4C8"), cream2 = hex("D8CCB0"), tab = hex("E6DCC4"), rail = hex("CBBD9C"),
    help = hex("B9AB8C"), grey = hex("9D917A"), disabled = hex("6F6452"),
    bronze = hex("7A5D36"), line1 = hex("5A4630"), line2 = hex("4A3A26"), line3 = hex("3A2C1D"),
    control = hex("6B5235"), boxEdge = hex("7A6448"), boxOff = hex("4A3C2A"), arrowOff = hex("5A4C3A"),
    bg = hex("16110C"), controlBg = hex("0F0B07"), boxBg = hex("0B0805"), pressed = hex("2A1F12"),
    slot = hex("D9A93A"), info = hex("9FD8E2"), fill = hex("8A6A2A"),
    danger = hex("FF7A5C"), dangerBg = hex("4A140E"), dangerText = hex("FFE0D6"), warn = hex("F0A090"),
    inner = hex("2A1F14"), white = { 1, 1, 1 }, black = { 0, 0, 0 },
    -- The wheels: a slot's kind, empty dots, the editor's boxes
    spell = hex("2F4A73"), item = hex("6B4A1C"), macro = hex("4F3466"), emptyDot = hex("6B5A44"),
    iconBg = hex("3E3A33"), panel = hex("120D08"), yours = hex("5FC0D0"), eventOff = hex("7A6E5A"),
}
local C = K.C

-- Forever's gamepad navigation hooks the global CreateFrame and refreshes
-- its button groups from the caller's (tainted) context. Creating frames
-- without a parent and parenting them afterwards isn't watched.
function K.NewFrame(frameType, name, parent, template)
    local f = CreateFrame(frameType, name, nil, template)
    if parent then
        f:SetParent(parent)
    end
    return f
end

---------------------------------------------------------------------------
-- Type: Friz Quadrata for titles and labels, the chat's font for help texts
---------------------------------------------------------------------------
function K.Text(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FONT, size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetWordWrap(false)
    fs:SetJustifyH("LEFT")
    if color then fs:SetTextColor(unpack(color)) end
    return fs
end

local function chatFont()
    return (ChatFontNormal and ChatFontNormal:GetFont()) or STANDARD_TEXT_FONT or "Fonts\\ARIALN.TTF"
end

function K.ChatText(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(chatFont(), size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetJustifyH("LEFT")
    if color then fs:SetTextColor(unpack(color)) end
    return fs
end

-- A solid colour texture
function K.Solid(parent, color, alpha, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetColorTexture(color[1], color[2], color[3], alpha or 1)
    return t
end

-- 9-slice: the `texCorner` px corners of a texW x texH texture are drawn at
-- `corner` px; edges and centre stretch.
function K.NineSlice(frame, file, texW, texH, texCorner, corner, layer)
    local u, v = texCorner / texW, texCorner / texH
    local cols = { { 0, u }, { u, 1 - u }, { 1 - u, 1 } }
    local rows = { { 0, v }, { v, 1 - v }, { 1 - v, 1 } }
    local parts = {}
    for r = 1, 3 do
        for c = 1, 3 do
            local t = frame:CreateTexture(nil, layer or "ARTWORK")
            t.coords = { cols[c][1], cols[c][2], rows[r][1], rows[r][2] }
            parts[#parts + 1] = t
        end
    end
    local tl, t, tr, l, m, r, bl, b, br = unpack(parts)
    tl:SetPoint("TOPLEFT"); tl:SetSize(corner, corner)
    tr:SetPoint("TOPRIGHT"); tr:SetSize(corner, corner)
    bl:SetPoint("BOTTOMLEFT"); bl:SetSize(corner, corner)
    br:SetPoint("BOTTOMRIGHT"); br:SetSize(corner, corner)
    t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    b:SetPoint("TOPLEFT", bl, "TOPRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    r:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); r:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    m:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); m:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")

    local slice = { parts = parts }
    function slice:SetFile(name)
        for _, p in ipairs(self.parts) do
            p:SetTexture(TEX .. name)
            p:SetTexCoord(unpack(p.coords))
        end
    end
    function slice:SetShown(shown)
        for _, p in ipairs(self.parts) do p:SetShown(shown) end
    end
    slice:SetFile(file)
    return slice
end

---------------------------------------------------------------------------
-- Rounded boxes: nine-slices of the ic_box textures (32 texels for 16 px,
-- corners of 4 px), tinted
---------------------------------------------------------------------------
function K.Slice(parent, file, layer, sub)
    local s = { parts = {} }
    local u = 8 / 32
    local cuts = { { 0, u }, { u, 1 - u }, { 1 - u, 1 } }
    for r = 1, 3 do
        for c = 1, 3 do
            local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
            t:SetTexture(TEX .. file)
            t:SetTexCoord(cuts[c][1], cuts[c][2], cuts[r][1], cuts[r][2])
            s.parts[#s.parts + 1] = t
        end
    end
    local tl, t, tr, l, m, rt, bl, b, br = unpack(s.parts)
    function s:SetPoints(region, inset)
        inset = inset or 0
        for _, p in ipairs(self.parts) do p:ClearAllPoints() end
        tl:SetPoint("TOPLEFT", region, "TOPLEFT", inset, -inset)
        tr:SetPoint("TOPRIGHT", region, "TOPRIGHT", -inset, -inset)
        bl:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", inset, inset)
        br:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -inset, inset)
        for _, corner in ipairs({ tl, tr, bl, br }) do corner:SetSize(4, 4) end
        t:SetPoint("TOPLEFT", tl, "TOPRIGHT"); t:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
        b:SetPoint("TOPLEFT", bl, "TOPRIGHT"); b:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
        l:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
        rt:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); rt:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
        m:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); m:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
    end
    function s:SetColor(color, alpha)
        for _, p in ipairs(self.parts) do p:SetVertexColor(color[1], color[2], color[3], alpha or 1) end
    end
    function s:SetShown(shown)
        for _, p in ipairs(self.parts) do p:SetShown(shown) end
    end
    s:SetPoints(parent)
    return s
end

-- A filled box with an edge: radius 3 (edge 2) or 4 (edge 1 or 2)
function K.Box(parent, radius, edge, layer, sub)
    local box = { fill = K.Slice(parent, format("ic_box%d", radius), layer, sub) }
    if edge then box.line = K.Slice(parent, format("ic_box%d_line%d", radius, edge), layer, (sub or 0) + 1) end
    function box:SetPoints(region, inset)
        self.fill:SetPoints(region, inset)
        if self.line then self.line:SetPoints(region, inset) end
    end
    -- No colour: that part stays hidden (an edge alone, a fill alone)
    function box:SetColors(fill, fillAlpha, line, lineAlpha)
        self.noFill, self.noLine = fill == nil, line == nil
        self.fill:SetShown(fill ~= nil and not self.hidden)
        if fill then self.fill:SetColor(fill, fillAlpha) end
        if self.line then
            self.line:SetShown(line ~= nil and not self.hidden)
            if line then self.line:SetColor(line, lineAlpha) end
        end
    end
    function box:SetShown(shown)
        self.hidden = not shown
        self.fill:SetShown(shown and not self.noFill)
        if self.line then self.line:SetShown(shown and not self.noLine) end
    end
    return box
end

---------------------------------------------------------------------------
-- Glyphs: the game's own, in the style of the pad in hand (Pad.lua), else
-- ours (textures/ic_g_*)
---------------------------------------------------------------------------
local FALLBACK = {
    A = "ic_g_a", B = "ic_g_b", X = "ic_g_x", Y = "ic_g_y", LB = "ic_g_lb", RB = "ic_g_rb",
    LT = "ic_g_lt", RT = "ic_g_rt", LS = "ic_g_ls", RS = "ic_g_rs",
    DPAD = "ic_g_dpad", DPAD_LR = "ic_g_dpad_lr", DPAD_UP = "ic_g_dpad_up",
}

local function hasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

function K.SetGlyph(tex, key)
    local atlas = IF.GlyphAtlas(key)
    if atlas then
        tex:SetAtlas(atlas)
        return
    end
    tex:SetTexture(TEX .. (FALLBACK[key] or "ic_g_a"))
    tex:SetTexCoord(0, 1, 0, 1)
end

-- A glyph; keys without an image as a grey pill with the button's name
function K.Glyph(parent, size)
    local g = K.NewFrame("Frame", nil, parent)
    g:SetSize(size, size)
    g.size = size
    g.tex = g:CreateTexture(nil, "ARTWORK")
    g.tex:SetAllPoints()
    local h = math.floor(size * 0.72 + 0.5)
    g.chip = {}
    for i, cut in ipairs({ { 0, 22 / 64 }, { 22 / 64, 42 / 64 }, { 42 / 64, 1 } }) do
        local t = g:CreateTexture(nil, "ARTWORK")
        t:SetTexture(TEX .. "ic_chip")
        t:SetTexCoord(cut[1], cut[2], 10 / 64, 54 / 64)
        t:SetHeight(h)
        g.chip[i] = t
    end
    g.chip[1]:SetPoint("LEFT")
    g.chip[1]:SetWidth(h / 2)
    g.chip[3]:SetPoint("RIGHT")
    g.chip[3]:SetWidth(h / 2)
    g.chip[2]:SetPoint("LEFT", g.chip[1], "RIGHT")
    g.chip[2]:SetPoint("RIGHT", g.chip[3], "LEFT")
    g.label = K.ChatText(g, math.max(9, math.floor(size * 0.38)), C.white)
    g.label:SetPoint("CENTER", 0, 0)
    g.label:SetJustifyH("CENTER")
    function g:Set(key)
        local image = IF.GlyphAtlas(key) ~= nil or FALLBACK[key] ~= nil
        self.tex:SetShown(image)
        for _, t in ipairs(self.chip) do t:SetShown(not image) end
        self.label:SetShown(not image)
        if image then
            K.SetGlyph(self.tex, key)
            self:SetSize(self.size, self.size)
        else
            self.label:SetText(IF.ButtonName(key))
            self:SetWidth(math.max(self.size * 0.75, self.label:GetStringWidth() + h * 0.6))
        end
        self:Show()
    end
    return g
end

-- A row of glyphs ("L1", "+", "R3": "+" is a plus sign): returns its width
function K.GlyphRow(parent, size)
    local row = K.NewFrame("Frame", nil, parent)
    row:SetSize(1, size)
    row.items = {}
    function row:Set(keys)
        local x = 0
        for i, key in ipairs(keys or {}) do
            local item = self.items[i]
            if not item then
                item = { glyph = K.Glyph(self, size), plus = K.Text(self, math.max(12, math.floor(size * 0.6)), C.cream) }
                item.plus:SetText("+")
                self.items[i] = item
            end
            item.glyph:ClearAllPoints()
            item.plus:ClearAllPoints()
            if key == "+" then
                item.glyph:Hide()
                item.plus:Show()
                item.plus:SetPoint("LEFT", x + 2, 0)
                x = x + item.plus:GetStringWidth() + 5
            else
                item.plus:Hide()
                item.glyph:Set(key)
                item.glyph:SetPoint("LEFT", x, 0)
                x = x + item.glyph:GetWidth() + 1
            end
        end
        for i = #(keys or {}) + 1, #self.items do
            self.items[i].glyph:Hide()
            self.items[i].plus:Hide()
        end
        self:SetWidth(math.max(1, x))
        return x
    end
    return row
end

-- A help bar hint: { keys, verb, press (the key a click presses) }
function K.H(keys, verb, press)
    return { keys = keys, verb = verb, press = press or keys[1] }
end

-- A help bar hint: its glyph(s), then a short verb; a click presses its key.
-- style = { glyph = px, font = pt, color } (default 30 / 15 / cream), or fontObject = a game font's name
-- instead of the last two
function K.Hint(parent, onPress, style)
    style = style or {}
    local size = style.glyph or 30
    local h = K.NewFrame("Button", nil, parent)
    h:SetHeight(size)
    h.glyphs = K.GlyphRow(h, size)
    h.glyphs:SetPoint("LEFT")
    h.verb = style.fontObject and h:CreateFontString(nil, "OVERLAY", style.fontObject)
        or K.Text(h, style.font or 15, style.color or C.cream)
    h:SetScript("OnClick", function(self) if self.press then onPress(self.press) end end)
    function h:Set(hint)
        local w = self.glyphs:Set(hint.keys)
        self.verb:ClearAllPoints()
        self.verb:SetPoint("LEFT", w + 6, 0)
        self.verb:SetText(hint.verb or "")
        self.press = hint.press
        self:SetWidth(w + 6 + self.verb:GetStringWidth())
        self:Show()
    end
    return h
end

---------------------------------------------------------------------------
-- The detail panel (right): what has the focus, explained. A title, a
-- state tag (a dot and a word), the help text, a cyan info line
---------------------------------------------------------------------------
function K.Detail(parent, width)
    local d = K.NewFrame("Frame", nil, parent)
    d:SetWidth(width)
    d.box = K.Box(d, 4, 1, "BACKGROUND", 1)
    d.box:SetPoints(d)
    d.box:SetColors(C.black, 0.72, C.line1, 1)
    local inner = width - 28
    d.icon = d:CreateTexture(nil, "ARTWORK")
    d.icon:SetSize(40, 40)
    d.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    d.title = K.Text(d, 19, C.title)
    d.title:SetWidth(inner)
    d.title:SetWordWrap(true)
    d.title:SetSpacing(5)
    d.dot = d:CreateTexture(nil, "ARTWORK")
    d.dot:SetTexture(TEX .. "ic_dot")
    d.dot:SetSize(10, 10)
    d.tag = K.ChatText(d, 13, C.cream)
    d.body = K.ChatText(d, 14, C.cream2)
    d.body:SetWidth(inner)
    d.body:SetWordWrap(true)
    d.body:SetSpacing(6)
    d.extra = K.ChatText(d, 14, C.info)
    d.extra:SetWidth(inner)
    d.extra:SetWordWrap(true)
    d.extra:SetSpacing(6)
    -- content = { icon, title, tag, tagColor, body, extra }
    function d:Set(content)
        content = content or {}
        local last
        local function place(region, gap)
            region:ClearAllPoints()
            if last then
                region:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -(gap or 10))
            else
                region:SetPoint("TOPLEFT", self, "TOPLEFT", 14, -14)
            end
            last = region
        end
        self.icon:SetShown(content.icon ~= nil)
        if content.icon then
            self.icon:SetTexture(content.icon)
            place(self.icon)
        end
        self.title:SetText(content.title or "")
        place(self.title)
        self.dot:SetShown(content.tag ~= nil)
        self.tag:SetShown(content.tag ~= nil)
        if content.tag then
            place(self.dot)
            local tc = content.tagColor or C.grey
            self.dot:SetVertexColor(tc[1], tc[2], tc[3])
            self.tag:ClearAllPoints()
            self.tag:SetPoint("LEFT", self.dot, "RIGHT", 8, 0)
            self.tag:SetText(content.tag)
        end
        self.body:SetShown(content.body ~= nil and content.body ~= "")
        if self.body:IsShown() then
            self.body:SetText(content.body)
            place(self.body)
        end
        self.extra:SetShown(content.extra ~= nil)
        if content.extra then
            self.extra:SetText(content.extra)
            place(self.extra)
        end
    end
    return d
end

---------------------------------------------------------------------------
-- Icons: a texture path, a file ID, or an atlas name
---------------------------------------------------------------------------
function K.SetIcon(tex, icon)
    if type(icon) == "string" and hasAtlas(icon) then
        tex:SetAtlas(icon)
    else
        tex:SetTexture(icon or 134400)
        tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
end

function K.RoundIcon(parent, size, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(size, size)
    local mask = parent:CreateMaskTexture()
    mask:SetAllPoints(t)
    if hasAtlas("CircleMask") then
        mask:SetAtlas("CircleMask")
    else
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    end
    t:AddMaskTexture(mask)
    return t
end

-- More above / below: the small gold triangles
function K.MoreArrows(parent)
    local up = parent:CreateTexture(nil, "OVERLAY")
    up:SetTexture(TEX .. "ic_tri")
    up:SetTexCoord(0, 1, 1, 0)
    up:SetSize(12, 12)
    up:SetVertexColor(C.dimGold[1], C.dimGold[2], C.dimGold[3])
    local down = parent:CreateTexture(nil, "OVERLAY")
    down:SetTexture(TEX .. "ic_tri")
    down:SetSize(12, 12)
    down:SetVertexColor(C.dimGold[1], C.dimGold[2], C.dimGold[3])
    return up, down
end
