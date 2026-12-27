-- Server half of the shop log (MZTZamazonTradeLog.lua): what arrived, what was answered and, when pieces are missing from a
-- sale, what the server sees in the seller's inventory instead.
if isClient() then return end

MZTShop = MZTShop or {}

local MAX_REASONS = 8

local function carried(container, depth, out)
    local items = container:getItems()
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        table.insert(out, item)
        if depth < 4 and item.IsInventoryContainer and item:IsInventoryContainer() and item:getInventory() then
            carried(item:getInventory(), depth + 1, out)
        end
    end
    return out
end

-- what keeps a piece out of a sale line, nil when nothing does
local function obstacle(item, line, player)
    local key = Zamazon.itemKey(item)
    if not Zamazon.sameCatalogEntry(key, line.fullType) then return "isType:" .. tostring(key) end
    if Zamazon.itemBroken(item) ~= (line.broken == true) then return "broken:" .. tostring(Zamazon.itemBroken(item)) end
    if not Zamazon.itemSellableShop(item, player) then
        return "notSellable" .. (item:isFavorite() and "+favourite" or "") .. (player:isEquipped(item) and "+equipped" or "")
    end
end

-- called while the sale is being refused, so the same item keys and checks are in force. Like the shop, it hands every piece
-- to one line only and stops at the first line that is short
local function explain(player, a)
    local all, byId, taken = carried(player:getInventory(), 0, {}), {}, {}
    for _, item in ipairs(all) do byId[item:getID()] = item end
    MZTShop.log("server #" .. tostring(a.reqId) .. " inventory holds " .. #all .. " pieces")
    for _, line in ipairs(type(a.items) == "table" and a.items or { a }) do
        if type(line) == "table" and type(line.fullType) == "string" then
            local wanted, found, reasons = tonumber(line.qty) or 1, 0, {}
            local plain = string.match(line.fullType, "^[^#]+")
            local function look(item, name)
                local why = item and (obstacle(item, line, player) or taken[item] and "takenByAnotherLine") or not item and "notInInventory"
                if not why then found, taken[item] = found + 1, true elseif #reasons < MAX_REASONS then table.insert(reasons, name .. "=" .. why) end
            end
            if type(line.ids) == "table" then
                for _, id in ipairs(line.ids) do look(byId[id], "#" .. tostring(id)) end
            else
                for _, item in ipairs(all) do
                    if found >= wanted then break end
                    if item:getFullType() == plain or not obstacle(item, line, player) then look(item, "#" .. tostring(item:getID())) end
                end
            end
            if found < wanted then
                MZTShop.log("server #" .. tostring(a.reqId) .. " short of " .. line.fullType .. (line.broken == true and "#broken" or "")
                    .. ": wanted " .. wanted .. " found " .. found .. " | " .. table.concat(reasons, ", "))
                return
            end
        end
    end
    MZTShop.log("server #" .. tostring(a.reqId) .. " refused, yet no line looks short")
end

function MZTShop.logServerTrades()
    local S = Zamazon and Zamazon.Srv
    if MZTShop.serverLogged or not (S and S.handlers and S.reply) then return end
    MZTShop.serverLogged = true
    if MZTShop.limitSellSlots then MZTShop.limitSellSlots() end     -- its refusals are logged too
    local current
    local reply = S.reply
    S.reply = function(player, reqId, op, ok, code, extra)
        if current then
            pcall(MZTShop.logResult, "server", current.op, reqId, ok, code, extra)
            if not ok and code == "noItems" and (current.args.items or current.args.fullType) then
                local fine, err = pcall(explain, player, current.args)
                if not fine then MZTShop.log("server could not look into the inventory: " .. tostring(err)) end
            end
        end
        return reply(player, reqId, op, ok, code, extra)
    end
    for _, op in ipairs(MZTShop.LOGGED) do
        local handler = S.handlers[op]
        if handler then
            S.handlers[op] = function(player, a)
                pcall(function()
                    MZTShop.logRequest("server " .. tostring(player:getUsername()), op, a)
                    MZTShop.log("server #" .. tostring(a.reqId) .. " scanner uses left=" .. tostring(S.dailyLeft(player, a.tier)))
                end)
                current = { op = op, args = a }
                local ok, err = pcall(handler, player, a)
                current = nil
                if not ok then
                    MZTShop.log("server #" .. tostring(a.reqId) .. " " .. op .. " failed: " .. tostring(err))
                    error(err, 0)
                end
            end
        end
    end
end

Events.OnServerStarted.Add(MZTShop.logServerTrades)
Events.OnGameStart.Add(MZTShop.logServerTrades)