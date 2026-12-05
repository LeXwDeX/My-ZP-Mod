--[[
WaterPipesRefresh - register sinks that WaterPipes misses, including sinks
placed as child sprites on counters, and add a player-triggered refresh.

WaterPipes 42.20:
  * IsBarrel() only checks a fixed sprite list.
  * GetBarrel() only scans square:getObjects(), not object:getChildSprites().
  * A sink placed on a counter is a child sprite, so it is never registered in
    gmd.Barrels and WaterPipes has already disabled the vanilla drink/fill menu.
  * There is no player-facing "rescan" action.

This file:
  * extends WPIso.barrelSprites with all vanilla sink item sprites found in the
    script manager, so industrial/household/moved sinks are recognised;
  * detects sink/bathroom/laundry sprites in child sprite layers;
  * adds a right-click "刷新水槽 (WaterPipes)" action that registers the square
    through WaterPipes' own WPVirtual.BarrelAdd command.
]]--

if not WPIso or type(WPIso.IsBarrel) ~= "function" then
    return
end

WPRefresh = WPRefresh or {}

-- Keep UI text out of Lua string literals. Some clients display non-ASCII
-- source literals as glyph indexes (observed as "74" instead of Chinese).
local function t(key)
    return getText and getText(key) or key
end

local function lower(value)
    return type(value) == "string" and string.lower(value) or ""
end

local function isFixtureName(name)
    local s = lower(name)
    if s == "" then return false end
    -- fixtures_sinks_01_65 is the industrial dishwasher, not a sink.
    if s == "fixtures_sinks_01_65" then return false end
    return string.find(s, "sink", 1, true) ~= nil
        or string.find(s, "basin", 1, true) ~= nil
        or string.find(s, "fixtures_bathroom_", 1, true) ~= nil
        or string.find(s, "appliances_laundry_", 1, true) ~= nil
end
WPRefresh.isFixtureName = isFixtureName

local function addSprite(name)
    if type(name) ~= "string" or name == "" then return end
    local list = WPIso.barrelSprites
    if type(list) ~= "table" then return end
    for i = 1, #list do
        if list[i] == name then return end
    end
    list[#list + 1] = name
end

local function installSprites()
    for i = 0, 35 do
        addSprite("fixtures_sinks_01_" .. i)
    end
    local manager = getScriptManager and getScriptManager()
    if not manager then return end
    local ok, items = pcall(function() return manager:getAllItems() end)
    if not ok or not items then return end
    for i = 0, items:size() - 1 do
        local item = items:get(i)
        local name = lower(item:getName())
        if string.find(name, "sink", 1, true) then
            addSprite(item:getWorldObjectSprite())
        end
    end
end
installSprites()

function WPRefresh.hasSink(square)
    if not square then return false end
    local objects = square:getObjects()
    if not objects then return false end
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if object then
            if WPIso.IsBarrel(object) then return true end
            local sprite = object:getSprite()
            if sprite and isFixtureName(sprite:getName()) then return true end
            local children = object:getChildSprites()
            if children then
                for j = 0, children:size() - 1 do
                    local child = children:get(j)
                    if child and isFixtureName(child:getName()) then return true end
                end
            end
        end
    end
    return false
end

local function halo(player, text, good)
    if not HaloTextHelper then return end
    if good and HaloTextHelper.addGoodText then
        HaloTextHelper.addGoodText(player, text)
    elseif HaloTextHelper.addBadText then
        HaloTextHelper.addBadText(player, text)
    end
end

function WPRefresh.refresh(square, player)
    if not square or not WPRefresh.hasSink(square) then
        if player then halo(player, t("IGUI_MyZombieTweaks_NoSink"), false) end
        return false
    end
    local modData = GetWPModData and GetWPModData()
    if not modData or not modData.Barrels or not WPVirtual or not WPVirtual.BarrelGet then
        return false
    end
    local x, y, z = square:getX(), square:getY(), square:getZ()
    if WPVirtual.BarrelGet(x, y, z) then
        if player then halo(player, t("IGUI_MyZombieTweaks_SinkRegistered"), false) end
        return false
    end
    local bid
    local building = square:getBuilding()
    if building and building:getDef() then
        bid = building:getDef():getIDString()
    end
    if isServer() then
        local commands = WPServer and WPServer.Commands
        if not commands or not commands.BarrelAdd then return false end
        commands.BarrelAdd(nil, { x = x, y = y, z = z, w = 0, wmax = 2000, bid = bid })
        TransmitWPModData()
    else
        if not WPVirtual.BarrelAdd then return false end
        WPVirtual.BarrelAdd(x, y, z, 2000, bid)
    end
    if player then halo(player, t("IGUI_MyZombieTweaks_SinkRefreshed"), true) end
    print("[MyZombieTweaks:WaterPipes] registered sink at " .. x .. "," .. y .. "," .. z)
    return true
end

local function refreshMissedSink(action)
    local square = action and action.square
    if square and not WPIso.GetBarrel(square) then
        WPRefresh.refresh(square)
    end
end

if isClient() then
    local function clickedSquare(worldObjects)
        local fetch = ISWorldObjectContextMenu and ISWorldObjectContextMenu.fetchVars
        if fetch and fetch.clickedSquare then
            return fetch.clickedSquare
        end
        if worldObjects then
            for i = 1, #worldObjects do
                local object = worldObjects[i]
                if object and object.getSquare then
                    local square = object:getSquare()
                    if square then return square end
                end
            end
        end
    end

    local function onFillWorldObjectContextMenu(playerNum, context, worldObjects, test)
        local square = clickedSquare(worldObjects)
        if not square or not WPRefresh.hasSink(square) then return end
        local player = getSpecificPlayer(playerNum)
        if not player then return end
        local option = context:addOption(t("ContextMenu_MyZombieTweaks_RefreshSink"), player, function(p)
            WPRefresh.refresh(square, p)
        end)
        if option and test then
            option.notAvailable = false
        end
    end
    Events.OnFillWorldObjectContextMenu.Add(onFillWorldObjectContextMenu)

    -- WaterPipes creates this event in its client Lua, after shared Lua loads.
    Events.OnGameStart.Add(function()
        local event = Events.OnBuildActionPerform
        if event then
            event.Remove(refreshMissedSink)
            event.Add(refreshMissedSink)
        end
        print("[MyZombieTweaks] WaterPipes sink refresh installed")
    end)
elseif isServer() then
    local function onMoveablesActionComplete(action)
        if action and action.mode == "place" then
            refreshMissedSink(action)
        end
    end

    -- WaterPipes fires this event from the shared moveables action. Its
    -- client-only handler creates the event only in the client's Lua state.
    Events.OnServerStarted.Add(function()
        if not Events.OnMoveablesActionComplete then
            LuaEventManager.AddEvent("OnMoveablesActionComplete")
        end
        local event = Events.OnMoveablesActionComplete
        event.Remove(onMoveablesActionComplete)
        event.Add(onMoveablesActionComplete)
        print("[MyZombieTweaks] WaterPipes server placement refresh installed")
    end)
end
