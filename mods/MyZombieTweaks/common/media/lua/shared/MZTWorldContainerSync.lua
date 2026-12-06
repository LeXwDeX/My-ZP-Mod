-- Resolve the exact world container named by YAII. Multiple objects on the
-- same square can expose containers with the same type.
MZTWorldContainerSync = MZTWorldContainerSync or {}
MZTWorldContainerSync.MAX_ITEMS = 32

function MZTWorldContainerSync.find(player, source)
    if type(source) ~= "string" or #source > 160 then
        return nil
    end
    local x, y, z, objectIndex, containerIndex, containerType =
        source:match("^obj:(%-?%d+):(%-?%d+):(%-?%d+):(%d+):(%d+):([^:]+)$")
    local current = player:getCurrentSquare()
    if not x or not current then
        return nil
    end
    x, y, z = tonumber(x), tonumber(y), tonumber(z)
    if z ~= current:getZ() or math.abs(x - current:getX()) > 10 or math.abs(y - current:getY()) > 10 then
        return nil
    end
    local cell = getCell()
    local square = cell and cell:getGridSquare(x, y, z)
    if not square then
        return nil
    end
    objectIndex, containerIndex = tonumber(objectIndex), tonumber(containerIndex)
    local objects = square:getObjects()
    local object = objectIndex < objects:size() and objects:get(objectIndex)
    if not object or containerIndex >= object:getContainerCount() then
        return nil
    end
    local container = object:getContainerByIndex(containerIndex)
    if container and container:getType() == containerType then
        return container
    end
end
