-- A card beside the profession window about the recipe it shows: its
-- colours on a bar with your skill on it, the chance of a point, about how
-- many crafts are left until it turns grey, what its reagents cost (a
-- vendor's price where a vendor sells one and the auction's) and what the
-- result brings at a vendor and at the auction house. Beside a trainer's
-- window too, about the recipe picked there; what a recipe item's recipe
-- costs and brings is in the item's tooltip. Only to look at: the game's
-- window keeps the controller.
local IF = ImprovedForever
local PR = IF.Professions
local K = IF.ConfigKit
local KC = K.C

local W, PAD, BAR_H = 300, 16, 10
local COLORS = {
    orange = { 1, 0.5, 0.25 }, yellow = { 1, 0.9, 0.2 }, green = { 0.25, 0.75, 0.25 }, grey = { 0.55, 0.55, 0.55 },
}
local HEX = { orange = "ff8040", yellow = "ffe633", green = "40bf40", grey = "8c8c8c" }

local card = K.NewFrame("Frame", "ImprovedForeverProfessionCard", UIParent, "DefaultPanelFlatTemplate")
card:SetWidth(W)
card:SetClampedToScreen(true)
card:Hide()
IF.Focus.Dock(card)
local title = card.TitleContainer and card.TitleContainer.TitleText
if title then title:SetText("Levelling") end

local name = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
name:SetPoint("TOPLEFT", PAD, -34)
name:SetPoint("RIGHT", -PAD, 0)
name:SetJustifyH("LEFT")
name:SetWordWrap(false)

-- The bar: a segment per colour, a mark at your skill, the thresholds under it
local bar = CreateFrame("Frame", nil, card)
bar:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -12)
bar:SetSize(W - 2 * PAD, BAR_H)
local segments, ticks = {}, {}
for i, key in ipairs({ "orange", "yellow", "green", "grey" }) do
    local seg = bar:CreateTexture(nil, "ARTWORK")
    seg:SetColorTexture(unpack(COLORS[key]))
    seg:SetHeight(BAR_H)
    segments[i] = seg
    ticks[i] = K.ChatText(bar, 10, KC.help)
end
local mark = bar:CreateTexture(nil, "OVERLAY")
mark:SetColorTexture(1, 1, 1)
mark:SetSize(2, BAR_H + 6)
local you = K.ChatText(bar, 10, KC.cream)

-- The text under the bar: one font string, a line each
local body = K.ChatText(card, 12, KC.cream)
body:SetWidth(W - 2 * PAD)
body:SetJustifyH("LEFT")
body:SetSpacing(3)

local function Money(copper)
    return GetMoneyString(math.floor(copper + 0.5), true)
end

-- A reagent's prices: a vendor's where one sells it, the auction's; each
-- nil when not known
local function ReagentPrices(itemID)
    local buy = IF.RecipeData.buy[itemID]
    local vendor = buy and IF.GameData.SoldByVendor(itemID) and buy or nil
    local A = IF.Auction
    return vendor, A and A.Price and A.Price(itemID)
end

-- The thresholds: orange from where it's learnt, yellow, green, grey
local function Thresholds(spell)
    local t = IF.RecipeData.trivial[spell]
    if not t or t[2] == 0 then return nil end
    local yellow, grey = math.min(t[1], t[2]), t[2]
    return { IF.GameData.LearnRank(spell) or 1, yellow, math.floor((yellow + grey) / 2), grey }
end

local function DrawBar(spell, skill)
    local th = Thresholds(spell)
    bar:SetShown(th ~= nil)
    if not th then return end
    local first, last = th[1], th[4] + math.max(5, math.floor((th[4] - th[2]) / 4))
    local width = bar:GetWidth()
    local function X(v) return (math.max(first, math.min(last, v)) - first) / (last - first) * width end
    for i, seg in ipairs(segments) do
        local from, to = X(th[i]), X(th[i + 1] or last)
        seg:ClearAllPoints()
        seg:SetPoint("LEFT", bar, "LEFT", from, 0)
        seg:SetWidth(math.max(1, to - from))
        ticks[i]:ClearAllPoints()
        ticks[i]:SetPoint("TOP", bar, "BOTTOMLEFT", from, -2)
        ticks[i]:SetText(th[i])
    end
    mark:ClearAllPoints()
    mark:SetPoint("CENTER", bar, "LEFT", X(skill), 0)
    you:ClearAllPoints()
    you:SetPoint("TOP", bar, "BOTTOMLEFT", X(skill), -14)
    you:SetText("You: " .. skill)
end

-- A recipe's cost and what it brings: a line per reagent; the sums
local function Worth(recipe)
    local reagents, sums = {}, {}
    local cost = 0
    for _, r in ipairs(recipe.reagents) do
        local item = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(r.itemID)) or ("item " .. r.itemID)
        local vendor, auction = ReagentPrices(r.itemID)
        -- (the cost: the cheaper of the two)
        local price = vendor and auction and math.min(vendor, auction) or vendor or auction
        if price and cost then cost = cost + price * r.per else cost = nil end
        local prices = {}
        if vendor then prices[#prices + 1] = Money(vendor * r.per) .. " |cff9d917a(vendor)|r" end
        if auction then prices[#prices + 1] = Money(auction * r.per) .. " |cff9d917a(auction)|r" end
        reagents[#reagents + 1] = ("%s ×%d  %s"):format(item, r.per,
            #prices > 0 and table.concat(prices, "  ") or "|cff9d917a?|r")
    end
    sums[1] = "|cffffd24aReagents per craft:|r " .. (cost and Money(cost) or "?")
    local out = recipe.output
    if out then
        local function Profit(income)
            if not cost then return "" end
            local p = income - cost
            return (p < 0 and "  |cffff7a5c-" or "  |cff5fd35f+") .. Money(math.abs(p)) .. "|r"
        end
        local sell = select(11, ((C_Item and C_Item.GetItemInfo) or GetItemInfo)(out))
        if sell and sell > 0 then
            sums[#sums + 1] = "|cffffd24aSold to a vendor:|r " .. Money(sell * recipe.makes) .. Profit(sell * recipe.makes)
        end
        local A = IF.Auction
        local net = A and A.UnitNet and A.UnitNet(out)
        local at = net and select(2, A.Price(out))
        sums[#sums + 1] = "|cffffd24aAt the auction house:|r " .. (net and (Money(net * recipe.makes)
            .. Profit(net * recipe.makes) .. "  " .. A.PriceAge(at)) or "?")
    end
    return reagents, sums
end

-- skill nil: you don't have the profession; recipe.unlearned: a trainer's,
-- the game counts no crafts of it
local function Lines(recipe, skill, difficulty)
    local reagents, sums = Worth(recipe)
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if not skill then return table.concat(reagents, "\n") .. "\n" .. table.concat(sums, "\n") end
    local spell = recipe.recipeID
    local color, chance = PR.Color(spell, skill, difficulty)
    if color then
        local tint = "|cff" .. HEX[color]
        add(tint .. "Chance of a point: " .. (chance and (math.floor(chance * 100 + 0.5) .. "%") or "?") .. "|r")
    end
    local crafts = color ~= "grey" and PR.CraftsToGrey(spell, skill)
    if color == "grey" then
        add("Grey: no more points")
    else
        add("Until grey: " .. (crafts and ("about " .. crafts .. " crafts") or "?"))
    end
    if not recipe.unlearned then add("You can make: " .. IF.Recipes.Craftable(spell)) end
    add(" ")
    for _, line in ipairs(reagents) do add(line) end
    for _, line in ipairs(sums) do add(line) end
    return table.concat(lines, "\n")
end
PR.CardLines = Lines

-- A recipe of the bundled data, as IF.Recipes.Read gives one (the game tells
-- only of recipes it has shown); nil: not known
local function Bundled(spell)
    local row = spell and IF.GameData.Recipes().rows[spell]
    if not row then return nil end
    local reagents = {}
    for i = 5, #row, 2 do reagents[#reagents + 1] = { itemID = row[i], per = row[i + 1] } end
    return { recipeID = spell, reagents = reagents, unlearned = true, skillLine = row[1],
        name = C_Spell.GetSpellName(spell) or "", makes = math.max(1, row[3]), output = row[2] > 0 and row[2] or nil }
end
PR.Bundled = Bundled

-- The recipe picked in a profession trainer's window. The game gives a
-- service's name only: the recipe of that name, one a trainer teaches first
local lastService, lastSpell
local function TrainerRecipe()
    local frame = _G.ClassTrainerFrame
    if not (frame and frame:IsShown() and C_Trainer.GetTrainerType() == Enum.TrainerType.Tradeskills) then return nil end
    local ok, service = pcall(function() return (GetTrainerServiceInfo(GetTrainerSelectionIndex())) end)
    if not (ok and service) or IF.Secret(service) then return nil end
    if service ~= lastService then
        local found
        local trainers = IF.WorldData and IF.WorldData.trainers or {}
        for spell in pairs(IF.GameData.Recipes().rows) do
            if C_Spell.GetSpellName(spell) == service then
                found = spell
                if trainers[spell] then break end
            end
        end
        lastService, lastSpell = found and service, found
    end
    return Bundled(lastSpell)
end

local function Refresh()
    local recipe, skill, difficulty
    if IF.Recipes.WindowUp() then
        local id = IF.Recipes.Shown()
        recipe = id and IF.Recipes.Read(id)
        skill = recipe and PR.Skill()
        if not skill then recipe = nil end
        local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
        difficulty = ok and info and info.relativeDifficulty
    else
        recipe = TrainerRecipe()
        skill = recipe and IF.GameData.PlayerSkills()[recipe.skillLine]
    end
    if not recipe then
        card:Hide()
        return
    end
    name:SetText(recipe.name)
    if skill then DrawBar(recipe.recipeID, skill) else bar:Hide() end
    body:ClearAllPoints()
    body:SetPoint("TOPLEFT", bar:IsShown() and bar or name, "BOTTOMLEFT", 0, bar:IsShown() and -30 or -10)
    body:SetText(Lines(recipe, skill, difficulty))
    card:SetHeight(34 + name:GetStringHeight() + (bar:IsShown() and 42 or 10) + body:GetStringHeight() + 2 * PAD)
    card:Show()
end
PR.RefreshCard = Refresh

-- With the profession window or the trainer's: shown with it, again on a
-- recipe picked, the bags, the skill or an item's data changing; nothing on
-- a timer
local EVENTS = { "TRADE_SKILL_LIST_UPDATE", "BAG_UPDATE_DELAYED", "SKILL_LINES_CHANGED", "GET_ITEM_INFO_RECEIVED" }
local events = CreateFrame("Frame")
events:SetScript("OnEvent", Refresh)

local hooked = {}
local function Hook(frame)
    if not frame or hooked[frame] then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function()
        for _, e in ipairs(EVENTS) do events:RegisterEvent(e) end
        Refresh()
    end)
    frame:HookScript("OnHide", function()
        local trainer = _G.ClassTrainerFrame
        if not (IF.Recipes.WindowUp() or trainer and trainer:IsShown()) then events:UnregisterAllEvents() end
        Refresh()
    end)
    local page = frame.CraftingPage
    if page and page.SelectRecipe then hooksecurefunc(page, "SelectRecipe", Refresh) end
    if frame == _G.ClassTrainerFrame then hooksecurefunc("ClassTrainer_SetSelection", Refresh) end
    if frame:IsShown() then Refresh() end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(_, _, addon)
    if addon == "Blizzard_Professions" then Hook(_G.ProfessionsFrame) end
    if addon == "Blizzard_TrainerUI" then Hook(_G.ClassTrainerFrame) end
end)
Hook(_G.ProfessionsFrame)
Hook(_G.ClassTrainerFrame)

-- A recipe item's tooltip: what its recipe makes, costs and brings
local function RecipeTip(tooltip, data)
    if tooltip ~= GameTooltip and tooltip ~= _G.ItemRefTooltip then return end
    local itemID = data and data.id
    if not itemID or IF.Secret(itemID) then return end
    local recipe = Bundled(IF.GameData.Recipes().teaches[itemID])
    if not recipe then return end
    tooltip:AddLine("Makes: " .. recipe.name .. (recipe.makes > 1 and " ×" .. recipe.makes or ""), 0.79, 0.64, 0.35)
    local _, sums = Worth(recipe)
    for _, line in ipairs(sums) do tooltip:AddLine(line, 1, 1, 1) end
end
PR.RecipeTip = RecipeTip
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
        pcall(RecipeTip, tooltip, data)
    end)
end
