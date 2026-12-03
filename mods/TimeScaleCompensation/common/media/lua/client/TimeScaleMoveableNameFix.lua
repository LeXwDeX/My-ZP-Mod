--[[
TimeScaleMoveableNameFix - Chinese names for moveable objects (client only).

B42 builds a world object's name as "<GroupName> <CustomName>" and the name is
what the radio window, the disassemble menu and picked-up items show. On a
dedicated server that string is baked in English, and a few vanilla tiles even
carry the literal placeholder `CustomName = CustomName`, producing names such
as "ValuTech CustomName".

The game already ships translations for these names in Moveables.json and
exposes Translator.getMoveableDisplayName(), so this wrapper only:

  1. repairs the `... CustomName` placeholder into a real device name
     ("ValuTech CustomName" -> "ValuTech Radio"),
  2. translates object names at the display points (radio/TV window title),
  3. translates picked-up Moveable item names.

Names that already contain Chinese are never touched. Display only; no object,
item or network data is written.
]]--

local SUFFIXES = { "Radio", "Ham Radio", "Television", "Computer", "Walkie Talkie" }

local function hasCJK(text)
    return type(text) == "string" and text:find("[\228-\233]") ~= nil
end

local function moveableText(name)
    if type(name) ~= "string" or name == "" then return nil end
    local ok, text = pcall(function() return Translator.getMoveableDisplayName(name) end)
    if ok and type(text) == "string" and text ~= "" and text ~= name then
        return text
    end
    return nil
end

-- "ValuTech CustomName" -> "ValuTech Radio" (the name that has a translation)
local function repairPlaceholder(name)
    if type(name) ~= "string" then return name end
    local prefix = name:match("^(.-)%s+CustomName$")
    if not prefix or prefix == "" then return name end
    for _, suffix in ipairs(SUFFIXES) do
        local candidate = prefix .. " " .. suffix
        if moveableText(candidate) then
            return candidate
        end
    end
    return name
end

local function translateName(name)
    if type(name) ~= "string" or name == "" or hasCJK(name) then return name end
    local fixed = repairPlaceholder(name)
    return moveableText(fixed) or moveableText(name) or fixed
end

-- 1) Fix the sprite-props name before any UI (disassemble menu, moveables
--    cursor, info panel) reads it.
if ISMoveableSpriteProps and ISMoveableSpriteProps.fromObject and not ISMoveableSpriteProps._tsNameFix then
    ISMoveableSpriteProps._tsNameFix = true
    local original = ISMoveableSpriteProps.fromObject
    function ISMoveableSpriteProps:fromObject(object)
        local props = original(self, object)
        if props and props.name then
            props.name = repairPlaceholder(props.name)
        end
        return props
    end
end

-- 2) Radio / TV window title comes straight from the device name.
if ISRadioWindow and ISRadioWindow.readFromObject and not ISRadioWindow._tsNameFix then
    ISRadioWindow._tsNameFix = true
    local original = ISRadioWindow.readFromObject
    function ISRadioWindow:readFromObject(playerObj, deviceObject)
        original(self, playerObj, deviceObject)
        if self.title then
            self.title = translateName(self.title)
        end
        return self
    end
end

-- 3) Picked-up furniture keeps the baked English name in the inventory.
local function fixItem(item)
    if not item then return 0 end
    local okName, current = pcall(function() return item:getName() end)
    if not okName or type(current) ~= "string" or current == "" or hasCJK(current) then
        return 0
    end
    local okMove, isMoveable = pcall(function() return instanceof(item, "Moveable") end)
    local newName
    if okMove and isMoveable then
        newName = translateName(current)
    else
        -- Radios/other devices keep their English device name in the item;
        -- only touch them when an exact Moveables translation exists.
        newName = moveableText(repairPlaceholder(current))
    end
    if not newName or newName == current then return 0 end
    local okSet = pcall(function() item:setName(newName) end)
    return okSet and 1 or 0
end

local function scanContainer(container, depth, budget)
    if not container or (depth or 0) > 4 or budget.left <= 0 then return 0 end
    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return 0 end
    local fixed = 0
    for i = 0, items:size() - 1 do
        if budget.left <= 0 then return fixed end
        budget.left = budget.left - 1
        local item = items:get(i)
        fixed = fixed + fixItem(item)
        if item then
            local okBag, isBag = pcall(function() return item:IsInventoryContainer() end)
            if okBag and isBag then
                local okInv, inv = pcall(function() return item:getInventory() end)
                if okInv and inv then
                    fixed = fixed + scanContainer(inv, (depth or 0) + 1, budget)
                end
            end
        end
    end
    return fixed
end

local function clientOnly()
    return not (isServer() and not isClient())
end

local function scanPlayer(playerObj)
    if not clientOnly() or not playerObj then return end
    scanContainer(playerObj:getInventory(), 0, { left = 800 })
end

local function scanOpenLoot()
    if not clientOnly() or not getPlayerLoot then return end
    local budget = { left = 800 }
    for playerIndex = 0, 3 do
        if getSpecificPlayer(playerIndex) then
            local page = getPlayerLoot(playerIndex)
            if page and page.inventory then
                scanContainer(page.inventory, 0, budget)
            end
        end
    end
end

Events.OnCreatePlayer.Add(function(_, playerObj) scanPlayer(playerObj) end)
Events.OnGameStart.Add(function() scanPlayer(getSpecificPlayer(0) or getPlayer()) end)

local lastScanMs = 0
local function throttledScan()
    local now = getTimestampMs and getTimestampMs() or 0
    if now - lastScanMs < 2000 then
        return
    end
    lastScanMs = now
    scanOpenLoot()
    scanPlayer(getSpecificPlayer(0) or getPlayer())
end

Events.OnRefreshInventoryWindowContainers.Add(function(_, state)
    if state ~= "end" then return end
    throttledScan()
end)