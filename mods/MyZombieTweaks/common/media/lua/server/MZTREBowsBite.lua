-- 生化危机怪物的咬伤：现实时间 5 分钟后愈合（用户定的时间）。
-- ResidentEvilBOWs 用 SetBitten(true, false)（不带丧尸感染），只标记“被咬”，没有愈合时间；包扎时游戏清掉这个标记，
-- 解开时只按剩余时间恢复，时间是 0，伤口就直接没了（42.23 BodyPart.setBandaged 字节码）。这里补上时间让它挨得过
-- 包扎，再在 5 分钟后治好。只管这种咬伤；原版丧尸咬伤和感染不碰。到点记在服务器的全局数据里（角色身上的数据会被
-- 客户端 transmitModData 整张盖掉），重启和下线后仍然有效。
if isClient() then return end

local HEAL_SECONDS = 5 * 60
local HOLD = 50                  -- 剩余时间：5 分钟里走不掉这么多，包扎解开后伤口还在
local CHECK_SECONDS = 5

local waiting, checkAt = {}, 0

-- { [角色名] = { [部位] = { due = 时间, sick = 记的时候是否已经感染 } } }
local function store()
    return ModData.getOrCreate("MZTREBowsBites")
end

local function part(player, index)
    return player:getBodyDamage():getBodyPart(BodyPartType.FromIndex(index))
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "REBows" or command ~= "dmg" or not player or not args or args.k ~= "bite" then return end
    local index = tonumber(args.p)
    if index and index >= 0 and index < BodyPartType.ToIndex(BodyPartType.MAX) then
        waiting[#waiting + 1] = { player = player, index = index }
    end
end)

-- 下一帧再记：那时对方模组一定已经处理过这条命令
local function note(now)
    local list = waiting
    waiting = {}
    for _, w in ipairs(list) do
        local player, key = w.player, tostring(w.index)
        if not player:isDead() then
            local p = part(player, w.index)
            local name = player:getUsername()
            local bites = store()[name] or {}
            -- 已经在走原版时间的咬伤（丧尸咬的）不接管；自己记过的再被咬一次，重新计 5 分钟
            if p:bitten() and (p:getBiteTime() <= 0 or bites[key]) then
                if p:getBiteTime() <= 0 then
                    p:setBiteTime(HOLD)
                    sendDamage(player)
                end
                bites[key] = { due = now + HEAL_SECONDS, sick = p:IsInfected() }
                store()[name] = bites
            end
        end
    end
end

local function heal(player, now)
    local name = player:getUsername()
    local bites = store()[name]
    if not bites then return end
    if player:isDead() then store()[name] = nil return end      -- 不带到下一个角色身上
    local done, changed = {}, false
    for key, bite in pairs(bites) do
        if now >= bite.due then
            done[#done + 1] = key
            local p = part(player, tonumber(key))
            -- 原来就感染的：治好伤口，感染照旧。中途才感染的（又被丧尸咬了）：整个不碰
            if bite.sick or not p:IsInfected() then
                p:SetBitten(false, false)      -- 单参数的 SetBitten 连 false 也会带上感染
                p:setBiteTime(0)
                if p:getBleedingTime() <= 0 then p:setBleeding(false) end
                changed = true
            end
        end
    end
    for _, key in ipairs(done) do bites[key] = nil end
    if changed then sendDamage(player) end
end

Events.OnTick.Add(function()
    if #waiting == 0 and getTimestamp() < checkAt then return end
    local now = getTimestamp()
    if #waiting > 0 then note(now) end
    if now < checkAt then return end
    checkAt = now + CHECK_SECONDS
    local online = getOnlinePlayers()
    for i = 0, (online and online:size() or 0) - 1 do heal(online:get(i), now) end
end)
