-- Actions a press, a touchpad corner or a wheel's slot can hold: a game
-- action ("spell:<id>", "item:<id>", "macro:<name>", "emote:<token>") or an
-- interface window ("map", "bags"...: the game's own button for it, clicked).
local _, IF = ...

local AC = {}
IF.Actions = AC

-- Emotes a slot can take (the slash command is "/" .. token)
-- { token, name }: each with its own icon in the radial menu's style
-- (textures/ic_emote_<token>, tools/make_emote_icons.py)
IF.EMOTES = {
    { "wave", "Wave" }, { "hello", "Hello" }, { "thank", "Thank" },
    { "cheer", "Cheer" }, { "dance", "Dance" }, { "laugh", "Laugh" },
    { "bow", "Bow" }, { "roar", "Roar" }, { "bye", "Bye" },
    { "clap", "Clap" }, { "cry", "Cry" }, { "flex", "Flex" },
    { "kiss", "Kiss" }, { "kneel", "Kneel" }, { "lol", "Lol" },
    { "no", "No" }, { "yes", "Yes" }, { "point", "Point" },
    { "rude", "Rude" }, { "salute", "Salute" }, { "sit", "Sit" },
    { "sleep", "Sleep" }, { "shy", "Shy" }, { "train", "Train" },
    { "chicken", "Chicken" }, { "thanks", "Thanks" }, { "followme", "Follow me" },
    { "charge", "Charge" }, { "attacktarget", "Attack target" },
    { "healme", "Heal me" }, { "oom", "Out of mana" }, { "flee", "Flee" },
}
local EMOTE_NAME, EMOTE_ICONS = {}, {}
for _, emote in ipairs(IF.EMOTES) do
    EMOTE_NAME[emote[1]] = emote[2]
    emote[3] = IF.TEX .. "ic_emote_" .. emote[1]
    EMOTE_ICONS[emote[1]] = emote[3]
end
IF.EMOTE_ICON = "Interface\\GossipFrame\\GossipGossipIcon"
function IF.SpellInfo(spell)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(spell)
        if info then return info.name, info.iconID, info.spellID end
        return nil
    end
    if GetSpellInfo then
        local name, _, icon, _, _, _, spellID = GetSpellInfo(spell)
        return name, icon, spellID
    end
end

function IF.ItemNameByID(id)
    local getName = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    return getName and getName(id)
end

-- The item's link, "Item <id>" while the client has not loaded it
function IF.ItemLinkByID(id)
    local _, link = (C_Item and C_Item.GetItemInfo or GetItemInfo)(id)
    return link or ("Item " .. id)
end

function IF.ItemIconByID(id)
    local getIcon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return getIcon and getIcon(id)
end

-- An action's name and icon (nil for one that no longer exists)
local function Parse(action)
    return (action or ""):match("^(%a+):(.+)$")
end

function IF.ActionInfo(action)
    local kind, value = Parse(action)
    if kind == "spell" then
        local name, icon = IF.SpellInfo(tonumber(value:match("^%d+")))
        return name, icon
    elseif kind == "item" then
        local id = tonumber(value)
        return IF.ItemNameByID(id) or ("item:" .. value), IF.ItemIconByID(id)
    elseif kind == "macro" then
        local name, icon = GetMacroInfo(value)
        return name, icon
    elseif kind == "emote" then
        return EMOTE_NAME[value] or value, EMOTE_ICONS[value] or IF.EMOTE_ICON
    end
end

-- The game's windows an action can open: the game's own button for it (the
-- first that exists in this client; only windows with one are offered).
-- Named and drawn as Forever's own radial menu shows them (its
-- gamepad-radial-icon-* art, the first this client has), else an icon.
local R = "gamepad-radial-icon-"
local WINDOWS = {
    -- (the radial's first page)
    { key = "character", label = "Character", radial = { R .. "character" },
        icon = "Interface\\Icons\\INV_Chest_Cloth_17", buttons = { "CharacterMicroButton" } },
    { key = "professions", label = "Professions", radial = { R .. "professions" },
        icon = "Interface\\Icons\\Trade_BlackSmithing", buttons = { "ProfessionMicroButton" } },
    { key = "bags", label = "Bags", radial = { R .. "bags" },
        icon = "Interface\\Icons\\INV_Misc_Bag_08", buttons = { "MainMenuBarBackpackButton", "BagsBarBackpackButton" } },
    { key = "spellbook", label = "Spellbook", radial = { R .. "spellbook" },
        icon = "Interface\\Icons\\INV_Misc_Book_09", buttons = { "SpellbookMicroButton", "PlayerSpellsMicroButton" } },
    { key = "gamemenu", label = "Game Menu", radial = { R .. "gamemenu" },
        icon = "Interface\\Icons\\INV_Misc_Gear_01", buttons = { "MainMenuMicroButton" } },
    { key = "questlog", label = "Quest & Maps", radial = { R .. "quests" },
        icon = "Interface\\Icons\\INV_Misc_Book_08", buttons = { "QuestLogMicroButton" } },
    { key = "talents", label = "Talents", radial = { R .. "talents" },
        icon = "Interface\\Icons\\Ability_Marksmanship", buttons = { "TalentMicroButton", "PlayerSpellsMicroButton" } },
    -- (its second)
    { key = "shop", label = "Shop", radial = { R .. "shop", R .. "store" },
        icon = "Interface\\Icons\\WoW_Store", buttons = { "StoreMicroButton" } },
    { key = "legacy", label = "Legacy", radial = { R .. "legacy" },
        icon = "Interface\\Icons\\Achievement_General", buttons = { "LegacyMicroButton", "LegacySystemMicroButton" } },
    { key = "groupfinder", label = "Group Finder", radial = { R .. "groupfinder", R .. "lfg", R .. "dungeonfinder" },
        icon = "Interface\\Icons\\INV_Misc_Eye_01", buttons = { "LFGMicroButton", "LFDMicroButton", "GroupFinderMicroButton" } },
    { key = "collections", label = "Collections", radial = { R .. "collections" },
        icon = "Interface\\Icons\\Ability_Mount_RidingHorse", buttons = { "CollectionsMicroButton" } },
    { key = "minimap", label = "Minimap Settings", radial = { R .. "minimap", R .. "minimapsettings", R .. "tracking" },
        icon = "Interface\\Icons\\INV_Misc_Map_01",
        buttons = { "MiniMapTrackingButton", "MiniMapTracking", "MinimapTrackingButton" } },
    { key = "buffs", label = "View Buffs", radial = { R .. "buffs", R .. "viewbuffs", R .. "auras" },
        icon = "Interface\\Icons\\Spell_Holy_WordFortitude", buttons = { "BuffFrameCollapseAndExpandButton" } },
    { key = "social", label = "Social", radial = { R .. "social", R .. "friends" },
        icon = "Interface\\Icons\\INV_Misc_GroupLooking", buttons = { "SocialsMicroButton", "FriendsMicroButton", "QuickJoinToastButton" } },
    { key = "guild", label = "Communities", radial = { R .. "communities", R .. "guild" },
        icon = "Interface\\Icons\\INV_BannerPVP_02", buttons = { "CommunitiesMicroButton", "GuildMicroButton" } },
    -- (its third)
    { key = "calendar", label = "Calendar", radial = { R .. "calendar" },
        icon = "Interface\\Icons\\INV_Misc_Note_02", buttons = { "GameTimeFrame", "CalendarMicroButton" } },
    { key = "clock", label = "Clock", radial = { R .. "clock", R .. "stopwatch" },
        icon = "Interface\\Icons\\INV_Misc_PocketWatch_01", buttons = { "TimeManagerClockButton" } },
    { key = "pvp", label = "PvP", radial = { R .. "pvp" },
        icon = "Interface\\Icons\\Ability_DualWield", buttons = { "PVPMicroButton", "HonorMicroButton" } },
    -- (ours; macroIcon: the game's icon nearest ours, for a crossbar slot's
    -- macro, which can't show a texture of an addon: Native.lua)
    -- (the Map module's toggle: a press opens the peek map, the next closes
    -- it; on a press that an override binding takes, a touchpad corner or
    -- a key, held or tapped as its setting says, PeekMap.lua. Without the
    -- module, the map's own button)
    { key = "peekmap", label = "Peek map", ours = true, desc = "Shows the map, see-through", icon = IF.TEX .. "ic_fn_peekmap",
        macroIcon = "Interface\\Icons\\INV_Misc_Map_01",
        buttons = { "ImprovedForeverPeekMapToggle", "WorldMapMicroButton", "MiniMapWorldMapButton", "QuestLogMicroButton" } },
    { key = "damage", label = "Damage", ours = true, desc = "Opens the Damage window", icon = IF.TEX .. "ic_mod_threat",
        macroIcon = "Interface\\Icons\\Ability_DualWield", buttons = { "ImprovedForeverDamageToggle" } },
    { key = "diary", label = "Diary", ours = true, desc = "Opens the Diary window", icon = IF.TEX .. "ic_mod_diary",
        macroIcon = "Interface\\Icons\\INV_Misc_Book_09", buttons = { "ImprovedForeverDiaryToggle" } },
    { key = "finances", label = "Finances", ours = true, desc = "Opens the Finances window", icon = IF.TEX .. "ic_mod_auction",
        macroIcon = "Interface\\Icons\\INV_Misc_Coin_01", buttons = { "ImprovedForeverFinancesToggle" } },
    { key = "loot", label = "Loot", ours = true, desc = "Opens the Loot window", icon = IF.TEX .. "ic_mod_gather",
        macroIcon = "Interface\\Icons\\INV_Misc_Bag_10", buttons = { "ImprovedForeverLootToggle" } },
    { key = "icmenu", label = "Improved Forever panel", ours = true, desc = "Opens this settings panel", icon = IF.TEX .. "ic_addon",
        macroIcon = "Interface\\Icons\\INV_Misc_Gear_01", buttons = { "ImprovedForeverMenuToggle" } },
    -- (other modules' windows: each there with its module)
    { key = "wiki", label = "Wiki", ours = true, desc = "Opens the Wiki on its search", icon = IF.TEX .. "ic_mod_wiki",
        macroIcon = "Interface\\Icons\\INV_Misc_Book_09", buttons = { "ImprovedForeverWikiToggle" } },
    { key = "wikitarget", label = "Wiki: target", ours = true, desc = "The target's Wiki page: where it is, what it drops and sells",
        icon = IF.TEX .. "ic_mod_wiki", macroIcon = "Interface\\Icons\\INV_Misc_Book_09", buttons = { "ImprovedForeverWikiTarget" } },
    { key = "wikirares", label = "Wiki: rares here", ours = true, desc = "The rare creatures of your zone, each shown on the map; in a dungeon all that live there",
        icon = IF.TEX .. "ic_mod_wiki", macroIcon = "Interface\\Icons\\Ability_Hunter_SniperShot", buttons = { "ImprovedForeverWikiRares" } },
    { key = "fishcollection", label = "Fish Collection", ours = true, desc = "Opens the Fish Collection",
        icon = IF.TEX .. "ic_mod_fishing", macroIcon = "Interface\\Icons\\Trade_Fishing",
        buttons = { "ImprovedForeverFishCollectionToggle" } },
    { key = "destroy", label = "Destroy", ours = true, desc = "Opens the Destroy panel", icon = IF.TEX .. "ic_mod_destroy",
        macroIcon = "Interface\\Icons\\INV_Misc_Bag_08", buttons = { "ImprovedForeverDestroyToggle" } },
    { key = "whatnow", label = "What now?", ours = true, desc = "Opens the What now? window: the quests to do next",
        icon = "Interface\\Icons\\INV_Misc_Map_01", macroIcon = "Interface\\Icons\\INV_Misc_Map_01",
        buttons = { "ImprovedForeverWhatNowToggle" } },
    -- (its press runs /reload itself: a /click to a button of ours is
    -- lost on key-down presses, the button answering only its release)
    { key = "reload", label = "Reload", ours = true, desc = "Reloads the interface (/reload)", macro = "/reload",
        icon = IF.TEX .. "ic_fn_reload", macroIcon = "Interface\\Icons\\Spell_Nature_Reincarnation", buttons = { "ImprovedForeverReload" } },
    -- (the Spoken addon's voice, through its slash command; command: there only with it)
    { key = "voicestop", label = "Spoken: stop", ours = true, desc = "Stops the voice and every line waiting",
        macro = "/spoken stop", command = "SPOKEN", icon = "Interface\\Icons\\Spell_Holy_Silence" },
    { key = "voiceskip", label = "Spoken: skip", ours = true, desc = "Skips the line speaking, the next one plays",
        macro = "/spoken skip", command = "SPOKEN", icon = "Interface\\Icons\\INV_Misc_Note_02" },
    -- (the game's binding, put on a press's own key by Override.lua: no
    -- button, no macro, so no crossbar slot, wheel or corner; presses: only
    -- among the Bindings tab's)
    { key = "autorun", label = "Autorun", ours = true, presses = true, binding = "TOGGLEAUTORUN",
        desc = "The game's autorun, moved off L3", icon = "Interface\\Icons\\Ability_Rogue_Sprint" },
    -- (no longer offered; kept for what holds it already)
    { key = "map", label = "World Map", hidden = true, icon = "Interface\\Icons\\INV_Misc_Map_01",
        buttons = { "WorldMapMicroButton", "MiniMapWorldMapButton", "QuestLogMicroButton" } },
    { key = "achievements", label = "Achievements", hidden = true, icon = "Interface\\Icons\\INV_Misc_Note_01",
        buttons = { "AchievementMicroButton" } },
    -- (the Group list's, a macro each, no button: AC.CATALOG)
    { key = "invite", label = "Invite target", group = true, desc = "/invite", macro = "/invite",
        icon = "Interface\\Icons\\INV_Letter_09" },
    { key = "trade", label = "Trade with target", group = true, desc = "/trade", macro = "/trade",
        icon = "Interface\\Icons\\INV_Misc_Coin_01" },
    { key = "follow", label = "Follow target", group = true, desc = "/follow", macro = "/follow",
        icon = "Interface\\Icons\\Ability_Tracking" },
    { key = "inspect", label = "Inspect target", group = true, desc = "/inspect", macro = "/inspect",
        icon = "Interface\\Icons\\INV_Misc_Spyglass_02" },
    -- (/leave leaves a chat channel)
    { key = "leavegroup", label = "Leave group", group = true, desc = "Leaves your party or raid",
        macro = "/run C_PartyInfo.LeaveParty()", icon = "Interface\\Icons\\Spell_ChargeNegative" },
}

-- A window's art: the radial menu's, else its icon
local function WindowIcon(action)
    for _, atlas in ipairs(action.radial or {}) do
        if IF.HasAtlas(atlas) then return atlas end
    end
    return action.icon
end

-- The Reload action's button: a press (or a corner) clicks it
-- A button a window of ours opens from (a key binding, a /click of a
-- press, a wheel or a corner): fn once a press. Registered for both edges,
-- a /click sending one of them; a key binding's sends both: acted on the
-- press, its release let go.
function AC.PressButton(name, fn)
    local b = CreateFrame("Button", name, UIParent)
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetScript("OnClick", function(self, _, down)
        if down then
            self.pressed = true
        elseif self.pressed then
            self.pressed = false
            return
        end
        fn()
    end)
    return b
end

AC.PressButton("ImprovedForeverReload", function() ReloadUI() end)

local ACTION_BY_KEY = {}
for _, action in ipairs(WINDOWS) do
    ACTION_BY_KEY[action.key] = action
end

-- One of the interface windows (a toggle: the same press closes it)
function AC.IsWindow(key)
    return ACTION_BY_KEY[key] ~= nil
end

-- Holds something (not "none")
-- The action the cursor holds (a spell, item or macro picked up), or nil
local function PlainFromCursor()
    local kind, a, _, d = GetCursorInfo()
    if kind == "spell" then
        local id = d or a
        if type(id) == "number" then return "spell:" .. id end
    elseif kind == "item" and type(a) == "number" then
        return "item:" .. a
    elseif kind == "macro" and a then
        local name = GetMacroInfo(a)
        if name then return "macro:" .. name end
    end
end

-- The cursor holds a spell, not its rank: a pinned rank picked up is kept here, with the
-- plain action the cursor answered right after, for as long as it still answers it
local pickedRank, pickedPlain
local cursorEvents = CreateFrame("Frame")
cursorEvents:RegisterEvent("CURSOR_CHANGED")
cursorEvents:SetScript("OnEvent", function()
    if pickedRank and PlainFromCursor() ~= pickedPlain then pickedRank, pickedPlain = nil, nil end
end)

-- ranked: a pinned rank picked up and still on the cursor answers pinned (the plain spell without it)
function AC.FromCursor(ranked)
    local action = PlainFromCursor()
    if ranked and action and action == pickedPlain then return pickedRank end
    return action
end

-- An action picked up onto the cursor (one a slot can't give: a window, an emote: nothing)
function AC.Pickup(action)
    pickedRank, pickedPlain = nil, nil
    local kind, value = (action or ""):match("^(%a+):(.+)$")
    if kind == "spell" then
        local pickup = (C_Spell and C_Spell.PickupSpell) or PickupSpell
        pickup(tonumber(value:match("^%d+")))
    elseif kind == "item" then
        local pickup = (C_Item and C_Item.PickupItem) or PickupItem
        pickup(tonumber(value))
    elseif kind == "macro" then
        PickupMacro(value)
    end
    -- (after the pickup: CURSOR_CHANGED comes during it, while the old pin would still be judged)
    if action and action:match("^spell:%d+:rank$") then pickedRank, pickedPlain = action, PlainFromCursor() end
end

function AC.IsBound(key)
    return key ~= nil and key ~= "none"
end

local function ActionButton(key)
    local action = ACTION_BY_KEY[key]
    for _, name in ipairs(action and action.buttons or {}) do
        local button = _G[name]
        if type(button) == "table" and button.Click then
            return name
        end
    end
end

-- Runs in this client: its macro or the game's binding, else a button of it found
local function Usable(key)
    local action = ACTION_BY_KEY[key]
    if action.command and not SlashCmdList[action.command] then return false end
    return action.macro ~= nil or action.binding ~= nil or ActionButton(key) ~= nil
end

-- "none" first, then every action this client can run.
function AC.Windows()
    local list = { "none" }
    for _, action in ipairs(WINDOWS) do
        if not action.hidden and Usable(action.key) then
            list[#list + 1] = action.key
        end
    end
    return list
end

-- An action: an interface window ("map"...), or "spell:<id>",
-- "item:<id>", "macro:<name>" (IF.ActionInfo), or "none"
local function IsGameAction(key)
    return type(key) == "string" and key:find(":", 1, true) ~= nil
end

function AC.Icon(key)
    if IsGameAction(key) then
        return select(2, IF.ActionInfo(key))
    end
    local action = ACTION_BY_KEY[key]
    return action and WindowIcon(action)
end

-- A spell's rank as the spellbook names it ("Rank 1"), for one known in
-- ranks; nil for one without ("Racial"...) or not in the book. Kept till the
-- book changes or its texts arrive (a book without rank texts, as at login
-- before they load, isn't kept)
local rankOf
local rankEvents = CreateFrame("Frame")
rankEvents:RegisterEvent("SPELLS_CHANGED")
rankEvents:RegisterEvent("SPELL_TEXT_UPDATE")
-- (the texts come once per spell, in bursts: the presses are built again once)
local rebuild = IF.Gathered(function()
    if not (IF.db and IF.Override) then return end
    IF.Override.Apply()
    IF.Override.ApplyKeys()
    if IF.Touch and not IF.InCombat() then IF.Touch.Apply() end
    -- (the Wheel module's R3 combinations; it keeps out of combat itself)
    if IF.ApplyRingBindings then IF.ApplyRingBindings() end
end)
rankEvents:SetScript("OnEvent", function(_, event)
    rankOf = nil
    -- (the texts came after the presses were built: build them again)
    if event == "SPELL_TEXT_UPDATE" then rebuild() end
end)
local function RankText(id)
    if not rankOf then
        local found, any = {}, false
        for _, spell in ipairs(IF.GetSpellbookSpells()) do
            for _, r in ipairs(spell.ranks) do
                if r.id and r.rank and r.rank:find("%d") then found[r.id] = r.rank any = true end
            end
        end
        if not any then return nil end
        rankOf = found
    end
    return id and rankOf[id]
end

-- A spell's action with its rank pinned ("spell:<id>:rank"): the press casts
-- that rank. Plain "spell:<id>" casts the highest known, as every press saved
-- before ranks could be picked
function AC.PinnedRank(id)
    return "spell:" .. id .. ":rank"
end

-- What the secure click runs for a region's action, or nil
function AC.Macro(key)
    if IsGameAction(key) then
        local kind, value = key:match("^(%a+):(.+)$")
        if kind == "spell" then
            local name = IF.ActionInfo(key)
            if not name then return nil end
            -- (by its name alone, the game casts the highest rank known: a rank
            -- is named only for a pinned one)
            local id, pinned = value:match("^(%d+)(:rank)$")
            local rank = pinned and RankText(tonumber(id))
            return "/cast " .. name .. (rank and ("(" .. rank .. ")") or "")
        elseif kind == "item" then
            return "/use item:" .. value
        elseif kind == "macro" then
            local _, _, body = GetMacroInfo(value)
            return body
        end
        return nil
    end
    local action = ACTION_BY_KEY[key]
    if action and action.macro then return action.macro end
    local name = ActionButton(key)
    if not name then return nil end
    return "/click " .. name
end

-- The windows a press or a corner can open, for the picker: the game's
-- (ours = false), or our own (ours = true: the peek map,
-- this panel); presses: with those that go on a press alone (Autorun)
function AC.InterfaceEntries(ours, presses)
    local entries = {}
    for _, key in ipairs(AC.Windows()) do
        local action = ACTION_BY_KEY[key]
        if key ~= "none" and not action.group and (presses or not action.presses)
            and (action.ours or false) == (ours or false) then
            entries[#entries + 1] = { action = key, name = AC.Label(key), icon = AC.Icon(key), sub = ACTION_BY_KEY[key].desc }
        end
    end
    return entries
end

-- One of ours (its own list in the picker)
function AC.IsOurs(key)
    local action = ACTION_BY_KEY[key]
    return action ~= nil and action.ours == true
end

-- The icon for a macro of an action: its game icon where its own is an
-- addon's texture (macroIcon), else its own
function AC.MacroIcon(key)
    local action = ACTION_BY_KEY[key]
    if action then return action.macroIcon or action.icon end
    return AC.Icon(key)
end

function AC.Label(key)
    if IsGameAction(key) then
        return IF.ActionInfo(key) or key
    end
    local action = ACTION_BY_KEY[key]
    if not action then
        return "Nothing"
    end
    return Usable(key) and action.label or (action.label .. " (not in this client)")
end


-- Every active spell in the spellbook, once per name, in book order:
--   { name, icon, tab, spellID }
function IF.GetSpellbookSpells()
    local spells, seen = {}, {}
    local function add(name, icon, tab, spellID, rank)
        if not name then return end
        if rank == "" then rank = nil end
        local at = seen[name]
        if at then
            -- (another rank of it, the book listing them low to high: the highest known one stands
            -- for the spell, in the place of its first; every rank kept in `ranks`)
            local spell = spells[at]
            if spellID then
                spell.spellID, spell.icon = spellID, icon or spell.icon
                spell.ranks[#spell.ranks + 1] = { id = spellID, rank = rank }
            end
        else
            spells[#spells + 1] = { name = name, icon = icon, tab = tab, spellID = spellID,
                ranks = { { id = spellID, rank = rank } } }
            seen[name] = #spells
        end
    end
    if GetNumSpellTabs and GetSpellBookItemInfo then
        for tab = 1, GetNumSpellTabs() or 0 do
            local tabName, _, offset, numSlots = GetSpellTabInfo(tab)
            for index = (offset or 0) + 1, (offset or 0) + (numSlots or 0) do
                local itemType, spellID = GetSpellBookItemInfo(index, "spell")
                if itemType == "SPELL" and not (IsPassiveSpell and IsPassiveSpell(index, "spell")) then
                    local name, rank = GetSpellBookItemName(index, "spell")
                    add(name, GetSpellBookItemTexture(index, "spell"), tabName, spellID, rank)
                end
            end
        end
    elseif C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local bank = Enum.SpellBookSpellBank.Player
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() or 0 do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info and not info.offSpecID then
                for index = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(index, bank)
                    if item and item.itemType == Enum.SpellBookItemType.Spell and not item.isPassive then
                        add(item.name, item.iconID, info.name, item.spellID, item.subName)
                    end
                end
            end
        end
    end
    return spells
end

local function ItemName(id)
    return (IF.ActionInfo("item:" .. id))
end

local function ItemIcon(id)
    return select(2, IF.ActionInfo("item:" .. id))
end

---------------------------------------------------------------------------
-- What a slot can take (the picker's lists): spells by spellbook tab,
-- usable items in the bags and equipped, macros, emotes
---------------------------------------------------------------------------
local function SpellEntries()
    local entries, lastTab = {}, nil
    for _, spell in ipairs(IF.GetSpellbookSpells()) do
        if spell.spellID then
            if spell.tab ~= lastTab then
                entries[#entries + 1] = { header = spell.tab or "Spells" }
                lastTab = spell.tab
            end
            entries[#entries + 1] = { action = "spell:" .. spell.spellID, name = spell.name, icon = spell.icon,
                ranks = spell.ranks }
        end
    end
    return entries
end

local function ItemSpell(id)
    local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    return getSpell and getSpell(id)
end

local function ContainerSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function ContainerItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then return C_Container.GetContainerItemID(bag, slot) end
    return GetContainerItemID and GetContainerItemID(bag, slot)
end

local function ItemEntries()
    local entries, seen = {}, {}
    local function add(id)
        if id and not seen[id] and ItemSpell(id) then
            seen[id] = true
            entries[#entries + 1] = { action = "item:" .. id, name = ItemName(id) or ("item:" .. id), icon = ItemIcon(id) }
        end
    end
    entries[#entries + 1] = { header = "Equipped" }
    for slot = 1, 19 do
        add(GetInventoryItemID("player", slot))
    end
    if #entries == 1 then entries[1] = nil end
    local before = #entries
    entries[#entries + 1] = { header = "Bags" }
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, ContainerSlots(bag) do
            add(ContainerItemID(bag, slot))
        end
    end
    if #entries == before + 1 then entries[#entries] = nil end
    return entries
end

local function MacroEntries()
    local entries = {}
    local global, perChar = GetNumMacros()
    local groups = {
        { "General macros", 1, global },
        { "Character macros", (MAX_ACCOUNT_MACROS or 120) + 1, (MAX_ACCOUNT_MACROS or 120) + perChar },
    }
    for _, group in ipairs(groups) do
        if group[3] >= group[2] then
            entries[#entries + 1] = { header = group[1] }
            for index = group[2], group[3] do
                local name, icon = GetMacroInfo(index)
                if name then
                    entries[#entries + 1] = { action = "macro:" .. name, name = name, icon = icon }
                end
            end
        end
    end
    return entries
end

local function EmoteEntries()
    local entries = {}
    for _, emote in ipairs(IF.EMOTES) do
        entries[#entries + 1] = { action = "emote:" .. emote[1], name = emote[2], icon = emote[3] or IF.EMOTE_ICON, sub = "/" .. emote[1] }
    end
    return entries
end

local SPELLS = { key = "spells", label = "Spells", entries = SpellEntries }
local ITEMS = { key = "items", label = "Items", entries = ItemEntries }
local MACROS = { key = "macros", label = "Macros", entries = MacroEntries }
local EMOTES = { key = "emotes", label = "Emotes", entries = EmoteEntries }
local GROUP = { key = "group", label = "Group", entries = function()
    local entries = {}
    for _, action in ipairs(WINDOWS) do
        if action.group then
            entries[#entries + 1] = { action = action.key, name = action.label, icon = action.icon, sub = action.desc }
        end
    end
    return entries
end }
AC.CATALOG = { SPELLS, ITEMS, MACROS, EMOTES, GROUP }

-- /if windows: each window an action can open, the button it would click
-- and the art it shows (the radial menu's, or not found in this client)
IF.AddCommand("windows", function()
    for _, action in ipairs(WINDOWS) do
        local art
        for _, atlas in ipairs(action.radial or {}) do
            if IF.HasAtlas(atlas) then art = atlas break end
        end
        IF.Print(action.label .. ": " .. (ActionButton(action.key) or "|cffff7a5cno button|r")
            .. (action.radial and ("  art: " .. (art or "|cffff7a5cnone|r")) or "")
            .. (action.hidden and "  (not offered)" or ""))
    end
end, ": the windows an action can open, in this client")

