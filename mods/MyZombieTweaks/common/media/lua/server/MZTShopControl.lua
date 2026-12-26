-- Changes shop prices and visibility on a running server, without a restart or a new release.
-- Other server code calls MZTShop.apply(lines); from outside, write the same lines to
-- Zomboid/Lua/MZTShopControl.txt, which is re-read every game minute:
--   price <fullType> <amount>      unprice <fullType>
--   carprice <script> <amount>     uncarprice <script>
--   hide <fullType>                show <fullType>
-- Blank lines and lines starting with # are ignored. Changes persist in the shop's own ModData, so
-- removing a line does not undo it: use unprice / uncarprice / show.
if isClient() then return end

MZTShop = MZTShop or {}
MZTShop.FILE = "MZTShopControl.txt"

local OPS = {
    price = { set = "price", value = true },
    unprice = { set = "price" },
    carprice = { set = "priceCar", value = true, car = true },
    uncarprice = { set = "priceCar", car = true },
    hide = { set = "hide", flag = true },
    show = { set = "hide" },
}

local function applyLine(Z, line)
    local op, key, amount = string.match(line, "^(%a+)%s+(%S+)%s*(%S*)$")
    local rule = op and OPS[op]
    if not rule then return false end
    if rule.car then
        if not Z.getVehicle(key) then return false end
    else
        -- variants share another item's entry, and only that item's key has any effect
        local entry = Z.CatalogByType[key]
        if not entry or ((rule.value or rule.flag) and entry.fullType ~= key) then return false end
    end
    local value = rule.flag
    if rule.value then
        value = tonumber(amount)
        if not value or value ~= math.floor(value) or value < Z.SHOP_PRICE_MIN or value > Z.SHOP_PRICE_MAX then
            return false
        end
        if not rule.car and not Z.manualPriceAllowed(key, false) then return false end
    end
    Z.ShopRules[rule.set][key] = value
    return true
end

-- returns how many lines were applied and the list of rejected ones
function MZTShop.apply(lines)
    local Z = Zamazon
    local applied, rejected = 0, {}
    if not (Z and Z.Srv and Z.ShopRules) then return applied, rejected end
    Z.Srv.ensurePrices()
    for _, raw in ipairs(lines) do
        local line = string.match(raw, "^%s*(.-)%s*$")
        if line ~= "" and string.sub(line, 1, 1) ~= "#" then
            if applyLine(Z, line) then applied = applied + 1 else table.insert(rejected, line) end
        end
    end
    if applied > 0 then
        Z.onShopRulesChanged()
        Z.Srv.pricesStamp = (Z.Srv.pricesStamp or 0) + 1
        if Z.Srv.offerRerollHidden then pcall(Z.Srv.offerRerollHidden) end
        Z.Srv.sendShopRules(nil)
    end
    return applied, rejected
end

function MZTShop.poll()
    local reader = getFileReader(MZTShop.FILE, false)
    if not reader then return end
    local lines = {}
    local line = reader:readLine()
    while line do
        table.insert(lines, line)
        line = reader:readLine()
    end
    reader:close()
    local content = table.concat(lines, "\n")
    -- remembered across restarts, so an unchanged file never overrides later edits made in the shop
    local state = ModData.getOrCreate("MZTShopControl")
    if content == state.last then return end
    state.last = content
    local applied, rejected = MZTShop.apply(lines)
    print("[MZTShop] applied " .. applied .. ", rejected " .. #rejected .. (rejected[1] and (": " .. table.concat(rejected, " | ")) or ""))
end

-- the shop's files are merged in at package time, so the server log has to show they are there
function MZTShop.report()
    local Z = Zamazon
    local count = 0
    if Z and Z.CatalogByType then
        for _ in pairs(Z.CatalogByType) do count = count + 1 end
    end
    print("[MZTShop] shop loaded: " .. tostring(Z ~= nil and Z.Srv ~= nil) .. ", catalog entries: " .. count)
end

Events.OnServerStarted.Add(MZTShop.report)
Events.EveryOneMinute.Add(MZTShop.poll)
