if isServer() then return end

-- Placing furniture from the inventory.
-- 1. The shop's furniture tool also offers the shop's own weapons and offers them first, so
--    "Place Furniture" on a turret held up a spear. Start with the piece that was clicked; the
--    rotate key still goes through the others.
-- 2. The game offers the option only for pieces loose in the main inventory. Offer it for pieces in
--    a carried bag or in the hands too: they are moved first, then the placing cursor opens.
MZTPlaceMoveable = MZTPlaceMoveable or {}
local M = MZTPlaceMoveable
local WAIT_MS = 15000
local PAST_SHOP_ITEMS = 1000000
local waiting

local function inHand(player, item)
    return player:getPrimaryHandItem() == item or player:getSecondaryHandItem() == item
end

local function ready(player, item)
    return item:getContainer() == player:getInventory() and not inHand(player, item)
end

-- the move runs as timed actions and the server confirms it, so the piece arrives a little later
function M.tick()
    if waiting then
        if ready(waiting.player, waiting.item) then
            local w = waiting
            waiting = nil
            ISMoveableContextMenu.openMovableCursor(w.item, w.player)
        elseif getTimestampMs() > waiting.till then
            waiting = nil
        end
    end
    if not waiting then Events.OnTick.Remove(M.tick) end
end

function M.fetchAndPlace(item, player)
    if inHand(player, item) then ISInventoryPaneContextMenu.unequipItem(item, player:getPlayerNum()) end
    ISInventoryPaneContextMenu.transferIfNeeded(player, item)
    waiting = { item = item, player = player, till = getTimestampMs() + WAIT_MS }
    Events.OnTick.Remove(M.tick)
    Events.OnTick.Add(M.tick)
end

function M.install()
    if M.installed or not (ISMoveableCursor and ISMoveableContextMenu) then return end
    M.installed = true

    local try = ISMoveableCursor.tryInitialItem
    function ISMoveableCursor:tryInitialItem(item)
        try(self, item)
        if item and instanceof(item, "Moveable") then
            self.zmzMode, self.zmzSel = "place", PAST_SHOP_ITEMS
        end
    end

    local create = ISMoveableContextMenu.createMenu
    function ISMoveableContextMenu.createMenu(context, item, player)
        create(context, item, player)
        local container = item:getContainer()
        if ready(player, item) or not container or not container:isInCharacterInventory(player) then return end
        -- radios have their own way of placing; the heaviest things cannot be stowed at all
        if instanceof(item, "Radio") or item:isForceDropHeavyItem() then return end
        local option = context:addOption(getText("IGUI_PlaceObject"), item, M.fetchAndPlace, player)
        option.itemForTexture = item
    end
end

Events.OnGameStart.Add(M.install)
