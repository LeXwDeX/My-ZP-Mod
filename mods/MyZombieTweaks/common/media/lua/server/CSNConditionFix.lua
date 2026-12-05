--[[
CSNConditionFix - hide meaningless "condition" values in CSN Storage Network.

Build 42 InventoryItem defaults conditionMax to 10 for every item, even when
the item script never defines ConditionMax.  CSN forwards conditionMax for all
rows and its UI displays "Condition x/y" whenever conditionMax > 0, so ordinary
objects such as Mov_Microwave (Furniture), food and materials appear to have
durability 10/10.

This server-side wrapper suppresses condition for item classes where condition
has no gameplay meaning.  Vanilla's own item tooltip only treats HandWeapon,
Clothing, vehicle parts (getMechanicType > 0) and items tagged SHOW_CONDITION as
condition-bearing, so mirror that rule here.  No item data is modified.
]]--

local function isConditionRelevant(item)
    if not item then
        return false
    end
    if instanceof(item, "HandWeapon") or instanceof(item, "Clothing") then
        return true
    end
    if type(item.getMechanicType) == "function" and item:getMechanicType() > 0 then
        return true
    end
    if ItemTag and ItemTag.SHOW_CONDITION and type(item.hasTag) == "function" then
        return item:hasTag(ItemTag.SHOW_CONDITION)
    end
    return false
end

local function install()
    if not CSNInventory or type(CSNInventory.describe) ~= "function" then
        return
    end
    if CSNInventory._mztConditionFix then
        return
    end

    local original = CSNInventory.describe
    function CSNInventory.describe(item, member)
        local row = original(item, member)
        if row and row.conditionMax and row.conditionMax > 0 and not isConditionRelevant(item) then
            row.condition = 0
            row.conditionMax = 0
        end
        return row
    end

    CSNInventory._mztConditionFix = true
    print("[MyZombieTweaks] CSN condition display fix installed")
end

Events.OnGameStart.Add(install)
install()