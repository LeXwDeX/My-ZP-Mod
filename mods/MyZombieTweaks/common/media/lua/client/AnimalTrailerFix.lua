--[[
AnimalTrailerFix - client-side fix for the vanilla animal-trailer context menu.

Build 42.22.2 ISVehicleMenu.onRemoveAnimalFromTrailer receives the selected
animal from the submenu, but constructs ISRemoveAnimalFromTrailer without it:

    ISTimedActionQueue.add(ISRemoveAnimalFromTrailer:new(playerObj, vehicle))

ISRemoveAnimalFromTrailer:complete() then calls
vehicle:removeAnimalFromTrailer(nil), so the action starts but removes nothing.
The animal panel (ISVehicleAnimalUI) already passes the animal correctly; this
wrapper only repairs the vehicle right-click submenu.

Display/selection only; no animal data is changed until the timed action runs.
]]--

if not isClient() then
    return
end

local function install()
    if not ISVehicleMenu or ISVehicleMenu._mztAnimalTrailerFix then
        return
    end
    if type(ISVehicleMenu.onRemoveAnimalFromTrailer) ~= "function" then
        return
    end

    function ISVehicleMenu.onRemoveAnimalFromTrailer(playerObj, animal, vehicle)
        if not playerObj or not vehicle or not animal then
            return
        end
        local vec = vehicle:getAreaCenter("AnimalEntry")
        local square
        if vec then
            square = getSquare(vec:getX(), vec:getY(), vehicle:getZ())
        elseif vehicle:getSquare() then
            square = vehicle:getSquare()
        end
        if not square then
            return
        end
        if luautils.walkAdj(playerObj, square) then
            ISTimedActionQueue.add(ISRemoveAnimalFromTrailer:new(playerObj, vehicle, animal))
        end
    end

    ISVehicleMenu._mztAnimalTrailerFix = true
    print("[MyZombieTweaks] animal trailer context-menu remove fix installed")
end

Events.OnGameStart.Add(install)
install()