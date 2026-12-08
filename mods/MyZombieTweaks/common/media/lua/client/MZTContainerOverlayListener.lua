-- MyZombieTweaks: generic vanilla container-overlay listener.
-- B42 shelves use ContainerOverlays, but some transfer mods (YAII and others)
-- bypass ISInventoryTransferAction:perform and therefore leave the shelf
-- overlay stale. This listener uses vanilla client events only: it does not
-- know YAII's module/command names and does not poll a tick.

MZTContainerOverlayListener = MZTContainerOverlayListener or {}
MZTContainerOverlayListener.VERSION = "0.3.10"

local lastCounts = {}
local pendingPages = {}
local transactionActive = false
local installed = false

local function log(message)
    print("[MyZombieTweaks:Overlay] " .. tostring(message))
end

local function getContainerCount(container)
    if not container or not container.getItems then
        return -1
    end
    local items = container:getItems()
    if not items or not items.size then
        return -1
    end
    return items:size()
end

local function getOverlayParent(container)
    if not container or not container.getParent then
        return nil
    end
    local parent = container:getParent()
    if parent and parent.getOverlaySprite then
        return parent
    end
    return nil
end

local function refreshContainer(container)
    local parent = getOverlayParent(container)
    if not parent or not ItemPicker or not ItemPicker.updateOverlaySprite then
        return
    end

    local count = getContainerCount(container)
    if count < 0 then
        return
    end

    -- Refresh once when the container is first observed, then only when its
    -- item count changes. This catches empty/few/many transitions without
    -- sending an overlay packet on every UI refresh.
    if lastCounts[container] == count then
        return
    end
    lastCounts[container] = count

    local ok, err = pcall(function()
        ItemPicker.updateOverlaySprite(parent)
    end)
    if not ok then
        log("overlay update failed: " .. tostring(err))
    end
end

local function refreshPage(page)
    if not page then
        return
    end
    local seen = {}
    local pane = page.inventoryPane
    local current = pane and pane.inventory
    if current then
        seen[current] = true
        refreshContainer(current)
    end
    if page.backpacks then
        for _, entry in ipairs(page.backpacks) do
            local inventory = entry and entry.inventory
            if inventory and not seen[inventory] then
                seen[inventory] = true
                refreshContainer(inventory)
            end
        end
    end
end

local function refreshOpenLootPages()
    if not getSpecificPlayer or not getPlayerLoot then
        return
    end
    for playerIndex = 0, 3 do
        if getSpecificPlayer(playerIndex) then
            local page = getPlayerLoot(playerIndex)
            if page then
                refreshPage(page)
            end
        end
    end
end

local function beginTransaction(page)
    if not page then
        return
    end
    if not transactionActive then
        transactionActive = true
    end
    pendingPages[page] = true
end

local function commitTransaction()
    if not transactionActive then
        return
    end
    transactionActive = false
    local pages = pendingPages
    pendingPages = {}
    for page in pairs(pages) do
        refreshPage(page)
    end
end

local function onContainerUpdate()
    -- OnContainerUpdate is argument-free at several B42 trigger sites.
    -- It is an event boundary, not a per-frame poll: do one coalesced pass.
    if transactionActive then
        for playerIndex = 0, 3 do
            if getSpecificPlayer and getSpecificPlayer(playerIndex) then
                local page = getPlayerLoot and getPlayerLoot(playerIndex)
                if page then pendingPages[page] = true end
            end
        end
        return
    end
    refreshOpenLootPages()
end

local function onRefreshInventoryWindowContainers(page, state)
    if state == "begin" or state == "beforeFloor" then
        beginTransaction(page)
    elseif state == "end" then
        if page then pendingPages[page] = true end
        commitTransaction()
    end
end

local function install()
    if installed then
        return
    end
    installed = true
    Events.OnContainerUpdate.Add(onContainerUpdate)
    Events.OnRefreshInventoryWindowContainers.Add(onRefreshInventoryWindowContainers)
    log("generic container-overlay listener active (" .. MZTContainerOverlayListener.VERSION .. ")")
end

MZTContainerOverlayListener._refreshOpenLootPages = refreshOpenLootPages
MZTContainerOverlayListener._refreshContainer = refreshContainer
MZTContainerOverlayListener._beginTransaction = beginTransaction
MZTContainerOverlayListener._commitTransaction = commitTransaction
MZTContainerOverlayListener.install = install

if not installed then
    install()
end
