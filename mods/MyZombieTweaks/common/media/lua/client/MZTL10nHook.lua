--[[
MZTL10nHook - client surfaces for the MZTL10n runtime localization layer.

  1. ISInventoryPane:refreshContainer  run providers on the pane's container just BEFORE the
     original builds its rows, so the first draw already shows the final name.
  2. OnGameStart                       preload provider data, scan the local player's inventory.
  3. OnCreatePlayer                    scan the new player's inventory.
  4. OnRefreshInventoryWindowContainers "end"  throttled fallback for places that never go
     through a pane refresh (nested bags, other windows); containers it changes are marked
     dirty so a pane that was already built redraws.
]]--

require "MZTL10n"
pcall(require, "ISUI/ISInventoryPane")

local SCAN_BUDGET = 800
local SCAN_INTERVAL_MS = 2000

local function installPaneHook()
    if not ISInventoryPane or not ISInventoryPane.refreshContainer then return false end
    if ISInventoryPane._mztL10n then return true end
    ISInventoryPane._mztL10n = true
    local original = ISInventoryPane.refreshContainer
    function ISInventoryPane:refreshContainer(...)
        pcall(MZTL10n.fixContainer, self.inventory)
        return original(self, ...)
    end
    return true
end

local function scanPlayer(playerObj)
    if not playerObj then return end
    pcall(MZTL10n.scanContainer, playerObj:getInventory(), 0, { left = SCAN_BUDGET })
end

local function scanOpenLoot()
    if not getPlayerLoot then return end
    local budget = { left = SCAN_BUDGET }
    for playerIndex = 0, 3 do
        if getSpecificPlayer(playerIndex) then
            local page = getPlayerLoot(playerIndex)
            if page and page.inventory then
                pcall(MZTL10n.scanContainer, page.inventory, 0, budget)
            end
        end
    end
end

if MZTL10n.active() then
    if not installPaneHook() then
        Events.OnGameStart.Add(installPaneHook)
    end

    Events.OnGameStart.Add(function()
        MZTL10n.preload()
        scanPlayer(getSpecificPlayer(0) or getPlayer())
    end)

    Events.OnCreatePlayer.Add(function(_, playerObj)
        scanPlayer(playerObj)
    end)

    local lastScanMs = 0
    Events.OnRefreshInventoryWindowContainers.Add(function(_, state)
        if state ~= "end" then return end
        local now = getTimestampMs and getTimestampMs() or 0
        if now - lastScanMs < SCAN_INTERVAL_MS then return end
        lastScanMs = now
        scanOpenLoot()
        scanPlayer(getSpecificPlayer(0) or getPlayer())
    end)
end
