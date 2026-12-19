-- The panel's quest experience: what the finished quests in your log
-- give when handed in, and whether it takes you to the next level; gone
-- with none finished or where the game shows no experience bar
local IF = ImprovedForever

local Log = C_QuestLog

-- The sum, and { title, xp } of each finished quest
local function Finished()
    local sum, list = 0, {}
    if not (Log and GetQuestLogRewardXP) then return sum, list end
    for i = 1, (Log.GetNumQuestLogEntries() or 0) do
        local info = Log.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and (Log.IsComplete(id) or (Log.ReadyForTurnIn and Log.ReadyForTurnIn(id))) then
            local xp = GetQuestLogRewardXP(id) or 0
            if xp > 0 then
                sum = sum + xp
                list[#list + 1] = { info.title or "?", xp }
            end
        end
    end
    return sum, list
end
IF.Panel.QuestXP = Finished

IF.Panel.Add({
    key = "questxp", label = "Quest experience", icon = "Interface\\GossipFrame\\ActiveQuestIcon",
    events = { "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP" },
    text = function()
        if not IF.Panel.Gaining() then return nil end
        local sum = Finished()
        if sum <= 0 then return nil end
        local text = "Quests +" .. BreakUpLargeNumbers(sum)
        local _, cur, max = IF.Panel.XPValues()
        if cur and cur + sum >= max then text = text .. " |cff5fd35flevel up|r" end
        return text
    end,
    tip = function(tip)
        tip:AddLine("Quest experience")
        for _, q in ipairs(select(2, Finished())) do
            tip:AddDoubleLine(q[1], BreakUpLargeNumbers(q[2]), 1, 1, 1, 1, 1, 1)
        end
    end,
})
