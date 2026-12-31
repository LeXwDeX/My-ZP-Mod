--[[
The army base house of AnruisiTown: MyZombieTweaks.jar moves its rooms back onto the house in the saved world. Here we check
that it worked and switch off the burglar alarm, which the game may roll anew because the building got another id. Every player's computer needs the rooms too, or no light shows there.
]]
local LOG = "[MyZombieTweaks] "

local function roomsAreBack()
    local grid = getWorld():getMetaGrid()
    return grid:getRoomAt(12339, 11653, 0) ~= nil and grid:getRoomAt(12349, 11656, 0) ~= nil
end

local function checkClient()
    if not isClient() then return end
    print(LOG .. (roomsAreBack() and "Anruisi base: this computer knows the northern rooms"
        or "WARN Anruisi base: this computer does not know the northern rooms, no light will show there"))
end

local function check()
    local grid = getWorld():getMetaGrid()
    for _, z in ipairs({ 0, -1 }) do
        local building = grid:getBuildingAt(12341, 11656, z)
        if building then building:setAlarmed(false) end
    end
    if roomsAreBack() then
        print(LOG .. "Anruisi base: the northern rooms are rooms")
    else
        print(LOG .. "WARN Anruisi base: the map changed again, the northern rooms are no rooms (BASE_ROOMS in the jar)")
    end
    local scripts, books = getScriptManager(), 0
    for _, skill in ipairs({ "Aiming", "Carpentry", "Mechanics", "Trapping" }) do
        if scripts:getCraftRecipe("Base.MZTPackBooks" .. skill) or scripts:getCraftRecipe("MZTPackBooks" .. skill) then books = books + 1 end
    end
    local vanilla = scripts:getCraftRecipe("PackSetOfBooks")
    print(LOG .. (books == 4 and not vanilla and "" or "WARN ") .. "book sets: " .. books .. " of 4 pack recipes, vanilla recipe "
        .. (vanilla and "still there" or "off"))
end

MZTAnruisiBase = MZTAnruisiBase or {}
if not MZTAnruisiBase.installed then
    MZTAnruisiBase.installed = true
    Events.OnServerStarted.Add(check)
    Events.OnGameStart.Add(checkClient)
end
