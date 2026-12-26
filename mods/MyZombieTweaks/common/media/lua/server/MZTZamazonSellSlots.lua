-- Every kind of item in a batch sale takes one of the day's scanner uses, the same rule the shop
-- window shows as sell slots. The shop itself charges one use for the whole batch.
if isClient() then return end

MZTShop = MZTShop or {}

function MZTShop.limitSellSlots()
    local S = Zamazon and Zamazon.Srv
    if MZTShop.slotsLimited or not (S and S.handlers and S.handlers.sellBatch) then return end
    MZTShop.slotsLimited = true
    local sell, count = S.handlers.sellBatch, S.dailyCount
    S.handlers.sellBatch = function(player, a)
        -- nil: this scanner has no daily limit
        local left = S.dailyLeft(player, a.tier)
        if not left then return sell(player, a) end
        local slots = type(a.items) == "table" and #a.items or 0
        if slots > left then return S.reply(player, a.reqId, "sell", false, "daily") end
        S.dailyCount = function(p, tier)
            for _ = 1, slots do count(p, tier) end
        end
        local ok, err = pcall(sell, player, a)
        S.dailyCount = count
        if not ok then error(err) end
    end
end

-- the client only knows the uses it was told about, so tell it when a new day gives them back
local lastDay
function MZTShop.newDay()
    local S = Zamazon and Zamazon.Srv
    local day = getGameTime():getDay()
    if day == lastDay or not (S and S.sendDaily) then return end
    lastDay = day
    local online = isServer() and getOnlinePlayers()
    if not online then
        if getPlayer() then S.sendDaily(getPlayer()) end
        return
    end
    for i = 0, online:size() - 1 do S.sendDaily(online:get(i)) end
end

Events.EveryTenMinutes.Add(MZTShop.newDay)
Events.OnServerStarted.Add(MZTShop.limitSellSlots)
Events.OnGameStart.Add(MZTShop.limitSellSlots)