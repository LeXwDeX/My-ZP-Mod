-- Every kind of item in a batch sale takes one of the day's scanner uses, the same rule the shop
-- window shows as sell slots. The shop itself charges one use for the whole batch.
if isClient() then return end

MZTShop = MZTShop or {}

-- a sale may name every piece to sell (ids on each line); the shop itself takes any piece of the type
local function onlyChosen(items, sell)
    local ids = {}
    for _, line in ipairs(type(items) == "table" and items or {}) do
        if type(line) ~= "table" or type(line.ids) ~= "table" then return sell() end
        for _, id in pairs(line.ids) do ids[id] = true end
    end
    local sellable = Zamazon.itemSellableShop
    Zamazon.itemSellableShop = function(item, player) return ids[item:getID()] == true and sellable(item, player) end
    local ok, err = pcall(sell)
    Zamazon.itemSellableShop = sellable
    if not ok then error(err, 0) end
end

-- the shop checks that a stake is full when the bet starts; it could be emptied before the draw
local function fullStake(handler, player, a)
    local sellable = Zamazon.itemSellable
    Zamazon.itemSellable = function(item, p) return not MZTShop.isPartial(item) and sellable(item, p) end
    -- the same item keys as when the bet began, or a decoration accepted then would be "gone" now
    local ok, err = pcall(MZTShop.withPartials, handler, player, a)
    Zamazon.itemSellable = sellable
    if not ok then error(err, 0) end
end

-- how many slots a batch fills. The window sends one line per item type and names the card it shows them on; which types
-- share a card depends on the player's language, so the server cannot work it out itself
local function slotsFilled(items)
    local count, seen = 0, {}
    for i, line in ipairs(type(items) == "table" and items or {}) do
        local card = type(line) == "table" and (line.card or line.fullType)
        local key = card and tostring(card) .. (line.broken == true and "#broken" or "") or i
        if not seen[key] then seen[key], count = true, count + 1 end
    end
    return count
end

function MZTShop.limitSellSlots()
    local S = Zamazon and Zamazon.Srv
    if MZTShop.slotsLimited or not (S and S.handlers and S.handlers.sellBatch) then return end
    MZTShop.slotsLimited = true
    local original, count = S.handlers.sellBatch, S.dailyCount
    local function sell(player, a)
        onlyChosen(a.items, function() MZTShop.withPartials(original, player, a) end)
    end
    for _, name in ipairs({ "sell", "igBegin" }) do
        local handler = S.handlers[name]
        if handler then S.handlers[name] = function(player, a) MZTShop.withPartials(handler, player, a) end end
    end
    local bet = S.handlers.igBet
    if bet then S.handlers.igBet = function(player, a) fullStake(bet, player, a) end end
    S.handlers.sellBatch = function(player, a)
        -- nil: this scanner has no daily limit
        local left = S.dailyLeft(player, a.tier)
        if not left then sell(player, a) return end
        local slots = slotsFilled(a.items)
        if slots > left then return S.reply(player, a.reqId, "sell", false, "daily") end
        S.dailyCount = function(p, tier)
            for _ = 1, slots do count(p, tier) end
        end
        local ok, err = pcall(sell, player, a)
        S.dailyCount = count
        if not ok then error(err, 0) end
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
