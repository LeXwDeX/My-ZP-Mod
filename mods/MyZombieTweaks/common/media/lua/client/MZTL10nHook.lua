--[[
MZTL10nHook - client surfaces for the MZTL10n runtime localization layer.

  0. MZTNative (Java agent 1.2.4+)     the engine localizes a name while it is written (server stats
     update, item transfer / resync). Names it has not seen are queued; OnTick solves them once with
     the providers and hands the text back. Without the agent everything below works as before.
  1. ISInventoryPane:refreshContainer  run providers on the pane's container just BEFORE the
     original builds its rows, so the first draw already shows the final name.
  2. OnGameStart                       preload provider data, scan the local player's inventory.
  3. OnCreatePlayer                    scan the new player's inventory.
  4. OnRefreshInventoryWindowContainers "end"  throttled fallback for places that never go
     through a pane refresh (nested bags, other windows); containers it changes are marked
     dirty so a pane that was already built redraws. Every 2 s without the agent, every 30 s with it.
]]--

require "MZTL10n"
pcall(require, "ISUI/ISInventoryPane")

local SCAN_BUDGET = 800
local SCAN_INTERVAL_MS = 2000
local NATIVE_SCAN_INTERVAL_MS = 30000
local DRAIN_BUDGET = 40

local native = type(MZTNative) == "table" and MZTNative.poll and MZTNative or nil

-- The agent only acts on a network client; single player keeps the scan.
local function nativeActive()
    return native ~= nil and isClient()
end

local function solvePending(item, raw)
    if item:getDisplayName() ~= raw then return end
    if MZTL10n.fixItem(item, raw) == 1 then
        MZTL10n.markDirty(item:getContainer())
    elseif MZTL10n.memoSafe then
        native.remember(item, raw, nil)
    end
end

local function drainPending()
    for _ = 1, DRAIN_BUDGET do
        local item, raw = native.poll()
        if not item then return end
        pcall(solvePending, item, raw)
    end
end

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

    if native then
        MZTL10n.onRenamed = native.remember
        -- Lua is being loaded for a server connection: read the English default names now, before any
        -- item of the world arrives. OnGameStart repeats it for the case isClient() was not set yet.
        if isClient() then pcall(native.prepare) end
        Events.OnTick.Add(function()
            if isClient() then drainPending() end
        end)
    end

    Events.OnGameStart.Add(function()
        if nativeActive() then pcall(native.prepare) end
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
        if now - lastScanMs < (nativeActive() and NATIVE_SCAN_INTERVAL_MS or SCAN_INTERVAL_MS) then return end
        lastScanMs = now
        scanOpenLoot()
        scanPlayer(getSpecificPlayer(0) or getPlayer())
    end)
end
