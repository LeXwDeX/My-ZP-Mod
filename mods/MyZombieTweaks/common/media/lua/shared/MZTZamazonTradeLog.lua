-- Log of every purchase and sale in the shop, written on both sides under one tag, so a deal that goes wrong can be traced
-- from console.txt and the server's DebugLog. Requests keep their number (#) on both sides.
MZTShop = MZTShop or {}

local PER_LINE, MAX_LISTED = 15, 400
-- purchases, sales and the other requests that take items or money for items
MZTShop.LOGGED = { "buy", "buyBatch", "sell", "sellBatch", "gamble", "igBegin", "igBet", "orderSell" }

function MZTShop.log(message) print("[MZT:ShopDiag] " .. message) end

-- a list in rows of a readable length; show: turns an element into text
function MZTShop.logList(head, list, show)
    local total = #list
    for first = 1, math.min(total, MAX_LISTED), PER_LINE do
        local parts = {}
        for i = first, math.min(total, MAX_LISTED, first + PER_LINE - 1) do table.insert(parts, show(list[i])) end
        MZTShop.log(head .. " " .. first .. "-" .. (first + #parts - 1) .. "/" .. total .. ": " .. table.concat(parts, ", "))
    end
end

local function showLine(line)
    if type(line) ~= "table" then return "?" .. tostring(line) end
    local named = type(line.ids) == "table" and " named=" .. #line.ids or ""
    return tostring(line.fullType) .. (line.broken == true and "#broken" or "") .. " x" .. tostring(line.qty or 1) .. named
end

function MZTShop.logRequest(who, op, a)
    local items = type(a.items) == "table" and a.items or nil
    local parts = { who .. " #" .. tostring(a.reqId) .. " " .. op }
    for _, key in ipairs({ "tier", "vehicle", "offer", "danger", "silent", "key", "index", "id" }) do
        if a[key] ~= nil then table.insert(parts, key .. "=" .. tostring(a[key])) end
    end
    if a.coupon ~= nil then table.insert(parts, "coupon=yes") end
    if items then
        local pieces = 0
        for _, line in ipairs(items) do pieces = pieces + (type(line) == "table" and tonumber(line.qty) or 1) end
        table.insert(parts, "lines=" .. #items .. " pieces=" .. pieces)
    elseif a.fullType ~= nil then
        table.insert(parts, showLine(a))
    end
    MZTShop.log(table.concat(parts, " "))
    if items then MZTShop.logList(who .. " #" .. tostring(a.reqId) .. " items", items, showLine) end
end

function MZTShop.logResult(who, op, reqId, ok, code, result, ms)
    local parts = { who .. " #" .. tostring(reqId) .. " " .. op .. " -> " .. (ok and "OK" or "REJECTED") .. " code=" .. tostring(code) }
    for _, key in ipairs({ "total", "fee", "danger", "daily", "n" }) do
        if result and result[key] ~= nil then table.insert(parts, key .. "=" .. tostring(result[key])) end
    end
    if ms then table.insert(parts, "after " .. ms .. " ms") end
    MZTShop.log(table.concat(parts, " "))
end

-- client: what is asked and what comes back. A request without a second line was never answered
function MZTShop.logClientTrades()
    if MZTShop.clientLogged or not (Zamazon and Zamazon.request) then return end
    MZTShop.clientLogged = true
    local logged, request = {}, Zamazon.request
    for _, op in ipairs(MZTShop.LOGGED) do logged[op] = true end
    Zamazon.request = function(op, args, callback)
        if not logged[op] then return request(op, args, callback) end
        args = args or {}
        local sent = getTimestampMs()
        local id = request(op, args, function(result)
            pcall(MZTShop.logResult, "client", op, result.reqId, result.ok, result.code, result, getTimestampMs() - sent)
            if callback then callback(result) end
        end)
        pcall(MZTShop.logRequest, "client", op, args)
        return id
    end
end

Events.OnGameStart.Add(MZTShop.logClientTrades)