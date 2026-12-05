--[[
SimpleSuppressorsFix - client-side reliability fix for SimpleSuppressors.

The Workshop mod offers "Remove <suppressor>" whenever a suppressor is attached,
but its ISRemoveSuppressor:isValid() checks the weapon with
getInventory():containsID(). In multiplayer that only looks at the player's
direct inventory, so a rifle inside a backpack, sling/back slot or nearby
container makes the action return false and ISTimedActionQueue.add() silently
refuses to start it.

This wrapper keeps the screwdriver requirement and the suppressor/part/calibre
checks, and only adds a recursive inventory / nearby-container fallback. It also
keeps the original item when the mod's start() getItemById() lookup returns nil.
]]--

if not isClient() then
    return
end

local function idOf(item)
    if not item then return nil end
    local ok, value = pcall(function() return item:getID() end)
    return ok and value or nil
end

local function sameItem(a, b)
    if not a or not b then return false end
    local ia, ib = idOf(a), idOf(b)
    if ia ~= nil and ib ~= nil then return ia == ib end
    return a == b
end

local function hasScrewdriver(character)
    local inventory = character and character:getInventory()
    if not inventory then return false end
    for _, fullType in ipairs({ "Base.Screwdriver", "Base.Screwdriver_Improvised", "Base.Screwdriver_Old" }) do
        if inventory:getFirstTypeRecurse(fullType) then return true end
    end
    return false
end

local function containerHasItem(container, item, depth)
    if not container or depth > 6 then return false end
    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return false end
    for index = 0, items:size() - 1 do
        local child = items:get(index)
        if sameItem(child, item) then return true end
        local childInventory
        local childOk, value = pcall(function() return child and child:getInventory() end)
        if childOk then childInventory = value end
        if childInventory and containerHasItem(childInventory, item, depth + 1) then
            return true
        end
    end
    return false
end

local function playerHasItem(character, item)
    if not character or not item then return false end
    local primary = character:getPrimaryHandItem()
    local secondary = character:getSecondaryHandItem()
    if sameItem(primary, item) or sameItem(secondary, item) then return true end
    return containerHasItem(character:getInventory(), item, 1)
end

local function partIsValid(part)
    if not part then return false end
    local compatibility = SimpleSuppressorsCompatibility
    if compatibility and compatibility.isSuppressor then
        local ok, isSuppressor = pcall(compatibility.isSuppressor, part)
        if not ok or not isSuppressor then return false end
    end
    if compatibility and compatibility.isPartEnabled then
        local ok, enabled = pcall(compatibility.isPartEnabled, part)
        if ok and enabled == false then return false end
    end
    return true
end

local function installRemoveFix()
    if type(ISRemoveSuppressor) ~= "table" or ISRemoveSuppressor._mztLocationFix then
        return
    end
    local original = ISRemoveSuppressor.isValid
    if type(original) ~= "function" then return end

    function ISRemoveSuppressor:isValid()
        local ok, valid = pcall(original, self)
        if ok and valid then return true end
        if not self.weapon or not self.partType then return false end
        if not hasScrewdriver(self.character) then return false end

        local part = self.weapon:getWeaponPart(self.partType)
        if not partIsValid(part) then return false end
        if not playerHasItem(self.character, self.weapon) then
            -- Sling/back slot, nested bag or a nearby container: the context
            -- menu already scoped the item to something the player can act on,
            -- and start() keeps the original object instead of re-looking it
            -- up in the main inventory.
            print("[MyZombieTweaks] SimpleSuppressors: weapon outside direct inventory; using object")
        end

        return true
    end
    ISRemoveSuppressor._mztLocationFix = true
end

local function installRemoveStartFix()
    if type(ISRemoveSuppressor) ~= "table" or ISRemoveSuppressor._mztStartFix then
        return
    end

    -- Original start() replaces self.weapon with
    -- getInventory():getItemById(...). That returns nil when the rifle is in a
    -- sling/back slot or nested bag, then the next setJobType() errors. Keep
    -- the original object when the lookup fails.
    function ISRemoveSuppressor:start()
        if not self.character then return end
        if isClient() and self.weapon then
            local item = self.character:getInventory():getItemById(self.weapon:getID())
            if item then self.weapon = item end
        end
        if not self.weapon then return end
        self.weapon:setJobType(getText("ContextMenu_SimpleSuppressors_Removing"))
        self.weapon:setJobDelta(0.0)
    end
    ISRemoveSuppressor._mztStartFix = true
end

local function installAll()
    installRemoveFix()
    installRemoveStartFix()
end

Events.OnGameStart.Add(installAll)
installAll()