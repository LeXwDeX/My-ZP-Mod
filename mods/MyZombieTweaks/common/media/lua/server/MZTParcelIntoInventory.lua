--[[
MZTParcelIntoInventory - a shop parcel opened on the ground gives its contents to the player
instead of leaving them on that square; what does not fit lands at the player's feet.

How: Zamazon already does exactly this for a parcel in the inventory. So before its own
handler sees "openParcel", a parcel on the ground is picked up. This file must be loaded
before Zamazon_CrateServer.lua (it is, by name); if it ever is not, the parcel is gone by the
time this runs and the shop's old behaviour stays.
]]--

local function findParcel(player, args)
    if type(args) ~= "table" or not args.itemId or type(args.x) ~= "number"
        or type(args.y) ~= "number" or type(args.z) ~= "number" then return nil end
    if player:getInventory():getItemById(args.itemId) then return nil end
    local sq = getCell():getGridSquare(args.x, args.y, args.z)
    if not sq or math.floor(player:getZ()) ~= sq:getZ()
        or IsoUtils.DistanceTo(player:getX(), player:getY(), sq:getX() + 0.5, sq:getY() + 0.5) > 4 then return nil end
    local objects = sq:getWorldObjects()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        local item = object and object:getItem()
        if item and item:getID() == args.itemId then return item, object, sq end
    end
end

Events.OnClientCommand.Add(function(module, command, player, args)
    if module ~= "Zamazon" or command ~= "openParcel" then return end
    local Z = Zamazon
    if not Z or not Z.isParcel or not Z.parcelContents then return end
    local item, object, sq = findParcel(player, args)
    if not item or not Z.isParcel(item) or item:getModData().ZamazonOpened or #Z.parcelContents(item) == 0 then return end
    sq:transmitRemoveItemFromSquare(object)
    object:removeFromWorld()
    object:removeFromSquare()
    item:setWorldItem(nil)
    local inv = player:getInventory()
    inv:AddItem(item)
    sendAddItemToContainer(inv, item)
end)
