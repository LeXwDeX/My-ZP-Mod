-- Dynamic Outposts (3791152383) gives nothing for beating a horde. Here every horde killed to the last at a claimed outpost
-- brings half a resupply of that outpost's kind into its supply crate. The regular resupply and its clock are not touched.
-- What is owed is kept in the outpost's saved state until the crate is loaded and the outpost works, as for a resupply.
if not isServer() then return end

local M = {}
MZTOutpostVictory = M
M.SHARE, M.MAX_OWED = 0.5, 3
M.SAID = "Defence reward put into the supply crate." -- players read it in their language: MZTOutpostsCN

local function states()
    local data = ModData.getOrCreate("ClaimableOutposts")
    return data and data.outposts or {}
end

-- a part of a number: what is left over is given that often
local function rounded(n)
    local whole = math.floor(n)
    return ZombRand(1000) < (n - whole) * 1000 and whole + 1 or whole
end

-- how many picks a whole resupply has now, as the mod counts them
function M.picks(outpost, state)
    local C, loot = ClaimableOutposts, ClaimableOutposts.Loot
    local pool, percent = loot.GetPoolForOutpost(outpost), C.GetLootAmountPercent(100) / 100
    local levels = C.Config.InfestationThreat and C.Config.InfestationThreat.threatLevels
    local effect = levels and levels[math.max(0, math.min(4, tonumber(state.threatLevel) or 0))]
    -- food is reduced by quantity, inside of the mod's own roll
    local threat = pool and pool.id == "food" and 1 or tonumber(effect and effect.lootMultiplier) or 1
    return loot.ClampCycleRollCount(outpost, rounded(loot.GetCycleBaseRollCount(outpost) * threat * percent), percent)
end

-- A whole resupply is drawn and a random half of its picks kept: the first picks are always the same kinds (what the mod
-- guarantees), so drawing only half as many would never bring the others.
function M.draw(outpost, state)
    local loot, all, kept = ClaimableOutposts.Loot, {}, {}
    local context = loot.CreateCycleContext(outpost, tonumber(state.threatLevel) or 0)
    for _ = 1, M.picks(outpost, state) do
        local batch = loot.RollRewardBatch(outpost, context)
        for _, reward in ipairs(batch) do loot.RecordCycleReward(context, reward.entry, reward.quantity or 1) end
        table.insert(all, batch)
    end
    for _ = 1, rounded(#all * M.SHARE) do
        for _, reward in ipairs(table.remove(all, ZombRand(#all) + 1)) do table.insert(kept, reward) end
    end
    for _, reward in ipairs(loot.RollCycleExtras(outpost, context)) do
        if rounded(M.SHARE) == 1 then table.insert(kept, reward) end
    end
    return kept
end

local function crateOf(outpost, state)
    local saved, cell = state.crate, getCell()
    if not saved or not saved.x or not cell or not cell:getGridSquare(saved.x, saved.y, saved.z) then return end
    local supply = ClaimableOutposts.SupplyCrate
    local crate = ClaimableOutposts.CrateIdentity.Resolve(state, cell, outpost, function(o) return (supply.CanReward(o)) == true end)
    local box = crate and supply.FindContainer(crate)
    if box and box:getParent() == crate then return box end
end

local function fill(outpost, state, box)
    local added = ArrayList.new()
    for _, reward in ipairs(M.draw(outpost, state)) do
        for _ = 1, math.max(1, math.floor(tonumber(reward.quantity) or 1)) do
            local item = box:AddItem(reward.type)
            if not item then break end
            pcall(ClaimableOutposts.Loot.PrepareRewardItem, item)
            added:add(item)
        end
    end
    if added:size() > 0 then
        box:setDrawDirty(true)
        sendAddItemsToContainer(box, added)
    end
    return added:size()
end

local function tell(state)
    local players = getOnlinePlayers()
    for i = 0, players and players:size() - 1 or -1 do
        local player = players:get(i)
        if ClaimableOutposts.IsPlayerAuthorizedForOutpost(state, player) then
            sendServerCommand(player, "ClaimableOutposts", "Say", { message = M.SAID })
        end
    end
end

function M.pay()
    local all = states()
    for _, outpost in ipairs(ClaimableOutposts.Config.Outposts or {}) do
        local state = all[outpost.id]
        local owed = state and state.mztDefended
        if owed then
            if not state.claimed or state.mztDefendedBy ~= state.claimedBy then
                state.mztDefended, state.mztDefendedBy = nil, nil -- lost or given up before it was brought
            elseif state.active == true and state.status == "active" and not state.disabledByHorde
                and not ClaimableOutposts.RewardSchedule.AttackBlocks(state) then
                local box = crateOf(outpost, state)
                if box then
                    -- taken off first: an error must not hand it out again every minute
                    state.mztDefended = owed > 1 and owed - 1 or nil
                    local n = fill(outpost, state, box)
                    print("[MyZombieTweaks] outpost defence reward at " .. tostring(outpost.id) .. ": " .. n .. " items")
                    if n > 0 then tell(state) end
                end
            end
        end
    end
end

function M.install()
    local C = ClaimableOutposts
    local spawner, loot = C and C.DynamicHordeSpawner, C and C.Loot
    if not (spawner and spawner.ResetHordeAttackFields and spawner.IsHordeFullyKilled and loot and loot.RollRewardBatch and loot.CreateCycleContext
        and loot.RecordCycleReward and loot.ClampCycleRollCount and loot.RollCycleExtras and loot.GetPoolForOutpost and loot.GetCycleBaseRollCount and loot.PrepareRewardItem and C.CrateIdentity
        and C.SupplyCrate and C.RewardSchedule and C.GetLootAmountPercent and C.IsPlayerAuthorizedForOutpost and sendAddItemsToContainer) then return false end
    -- every end of an attack passes here; only a beaten one still has all of its zombies counted as killed
    local reset = spawner.ResetHordeAttackFields
    spawner.ResetHordeAttackFields = function(state)
        local won = state and state.claimed == true and spawner.IsHordeFullyKilled(state)
        reset(state)
        if won then
            local before = state.mztDefendedBy == state.claimedBy and state.mztDefended or 0
            state.mztDefended, state.mztDefendedBy = math.min(M.MAX_OWED, before + 1), state.claimedBy
        end
    end
    Events.EveryOneMinute.Add(M.pay)
    return true
end

Events.OnServerStarted.Add(function()
    if not getActivatedMods():contains("claimableoutposts_dynamic_hordes") then return end
    print("[MyZombieTweaks] outpost defence reward " .. (M.install() and "on" or "NOT applied (Dynamic Outposts changed)"))
end)
