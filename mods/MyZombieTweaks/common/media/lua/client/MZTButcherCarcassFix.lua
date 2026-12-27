--[[
MZTButcherCarcassFix - butchering a Meat Expansion carcass (Workshop 3700009701) works in multiplayer.

Queued Actions reported "Skipped" for two reasons:
- A knife inside a bag was equipped straight from there; the game only equips from the main inventory.
- A carcass that is carried is dropped first. In multiplayer the one on the ground is a new object with the same id, while
  the action kept looking at the old one. The new one also takes a moment to arrive from the server.
The menu option is handed over by MeatExpansionHuntingCN.lua.
]]--

if isServer() then return end

MZTButcherCarcass = { WAIT_MS = 3000 }
local FIX = MZTButcherCarcass

local function isOnGround(item)
    local worldItem = item:getWorldItem()
    return worldItem ~= nil and worldItem:getSquare() ~= nil
end

local function onSquare(x, y, z, id)
    local square = getCell():getGridSquare(x, y, z)
    local objects = square and square:getWorldObjects()
    for i = 0, objects and objects:size() - 1 or -1 do
        local item = objects:get(i):getItem()
        if item and item:getID() == id then return item end
    end
end

-- true when the carcass lies on the ground; the action then points at the object lying there
local function locate(action)
    if isOnGround(action.carcass) then return true end
    local x, y, z = math.floor(action.character:getX()), math.floor(action.character:getY()), math.floor(action.character:getZ())
    for dx = -2, 2 do
        for dy = -2, 2 do
            local found = onSquare(x + dx, y + dy, z, action.carcass:getID())
            if found and isOnGround(found) then
                action.carcass = found
                return true
            end
        end
    end
    return false
end

function FIX.install()
    if not MEH_ISButcherCarcass or FIX.installed then return end
    FIX.installed = true

    local isValid, waitToStart = MEH_ISButcherCarcass.isValid, MEH_ISButcherCarcass.waitToStart
    function MEH_ISButcherCarcass:isValid()
        if self.carcass and not locate(self) and not self:isStarted() then return not self.mztGaveUp end
        return isValid(self)
    end
    function MEH_ISButcherCarcass:waitToStart()
        if locate(self) then return waitToStart(self) end
        self.mztWaitSince = self.mztWaitSince or getTimestampMs()
        self.mztGaveUp = getTimestampMs() - self.mztWaitSince > FIX.WAIT_MS
        return true
    end
end

-- option: the mod's "Butcher ..." menu option; worldObjects: what was clicked in the world, nil for the inventory
function FIX.prepare(playerIndex, option, worldObjects)
    local onSelect = option.onSelect
    if not onSelect then return end
    option.onSelect = function(...)
        local player = getSpecificPlayer(playerIndex)
        for _, object in ipairs(worldObjects or {}) do
            local item = instanceof(object, "IsoWorldInventoryObject") and object:getItem()
            if item and MeatExpansionHunting.Carcasses[item:getFullType()] then
                local square = object:getSquare()    -- none when someone took it meanwhile
                if not square or not luautils.walkAdj(player, square) then return end
                break
            end
        end
        local knife = MeatExpansionHunting.findButcherKnife(player)
        if knife then ISInventoryPaneContextMenu.transferIfNeeded(player, knife) end
        return onSelect(...)
    end
end

-- the server's count of the portions left, for the menu and the shop
function FIX.onServerCommand(module, command, args)
    if module ~= "MeatExpansionHunting" or command ~= "ButcherResult" or type(args) ~= "table" then return end
    local carcass = args.remaining and args.x and onSquare(args.x, args.y, args.z, args.id)
    local data = carcass and carcass:getModData().MeatExpansionHunting
    if data then data.remainingMeat = args.remaining end
end

Events.OnGameStart.Add(FIX.install)
Events.OnServerCommand.Add(FIX.onServerCommand)
