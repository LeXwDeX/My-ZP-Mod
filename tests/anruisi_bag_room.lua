-- Regression tests for MZTAnruisiBagRoom: AnruisiTown replaces ItemContainer.hasRoomFor for every bag without asking
-- the function that was there before (Void Storage's unlimited storage, Unified Carts' parked cart, the game's rules).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).
-- lua5.1 anruisi_bag_room.lua [dir]   dir holds the real MilitaryStorageBackpackCapacity.lua and, if installed,
-- TFC_VoidStorage_Shared.lua and ParkedRoom.lua (tools/verify.sh copies them on the game server); without it the
-- models below, which have the same shape, are used alone.

_G.next = nil

local PATCH = "mods/MyZombieTweaks/common/media/lua/shared/MZTAnruisiBagRoom.lua"
local REAL = arg and arg[1]
local realPrint = print

local function check(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg), 2) end
end
local function eq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")", 2)
    end
end

-- ---- a small game: Java-like classes, whose methods live in __classmetatables[class].__index

local index, handlers, printed, server, activeMods

local function newGame(isServerSide)
    server = isServerSide
    printed, handlers, activeMods = {}, {}, { AnruisiTown = true }
    print = function(s) printed[#printed + 1] = tostring(s) end
    MZTAnruisiBagRoom, TFC_InfiniteStorage_Enabled, UnifiedCarts = nil, nil, nil
    index = {
        getContainingItem = function(self) return rawget(self, "item") end,
        getContentsWeight = function(self) return rawget(self, "contents") end,
        getVehiclePart = function() return nil end,
        getEffectiveCapacity = function(self) return rawget(self, "capacity") end,
        getType = function(self) return rawget(self, "kind") or "bag" end,
        -- the game: weight against capacity, and never more than the floor tile allows
        hasRoomFor = function(...)
            if select("#", ...) ~= 3 then error("Java: wrong number of arguments") end
            local self, _, thing = ...
            if rawget(self, "java") ~= true then error("Java: not an ItemContainer") end
            if rawget(self, "blocked") then return false end
            local weight = type(thing) == "number" and thing or thing.weight
            return self.contents + weight <= self.capacity
        end,
    }
    ItemContainer = { class = "ItemContainer.class" }
    __classmetatables = { [ItemContainer.class] = { __index = index } }
    CharacterTrait = { ORGANIZED = "organized", DISORGANIZED = "disorganized" }
    ISBaseTimedAction = { derive = function() return {} end }
    instanceof = function(o, class)
        return type(o) == "table" and rawget(o, "java") == true and rawget(o, "class") == class
    end
    isServer = function() return server end
    isClient = function() return not server end
    getActivatedMods = function() return { contains = function(_, id) return activeMods[id] == true end } end
    Events = {}
    for _, name in ipairs({ "OnGameBoot", "OnInitGlobalModData", "OnGameStart", "OnServerStarted" }) do
        handlers[name] = {}
        Events[name] = { Add = function(fn) table.insert(handlers[name], fn) end }
    end
end

local function fire(name)
    for _, fn in ipairs(handlers[name]) do fn() end
end

-- the events of one start, in the order of the game (IsoWorld.init, then OnServerStarted / OnGameStart)
local function start()
    if not server then fire("OnGameBoot") end
    fire("OnInitGlobalModData")
    fire(server and "OnServerStarted" or "OnGameStart")
end

local function container(o)
    o.java, o.class = true, "ItemContainer"
    return setmetatable(o, { __index = index })
end
local function item(fullType, weight, onFloor)
    return {
        java = true, class = "InventoryItem", weight = weight,
        getFullType = function() return fullType end,
        getUnequippedWeight = function(self) return self.weight end,
        getActualWeight = function(self) return self.weight end,
        setActualWeight = function(self, w) self.weight = w end,
        getWorldItem = function() return onFloor and {} or nil end,
    }
end
local function player(trait)
    return { java = true, class = "IsoPlayer", hasTrait = function(_, t) return t == trait end, getInventory = function() return nil end }
end

local function logged(text)
    for _, line in ipairs(printed) do if line:find(text, 1, true) then return true end end
    return false
end

-- ---- the other mods

local function modelAnruisi()
    local event = isServer() and Events.OnServerStarted or Events.OnGameStart
    event.Add(function()
        local capacity = index.getEffectiveCapacity
        index.getEffectiveCapacity = function(self, who)
            local it = self:getContainingItem()
            if it == nil or it:getFullType() ~= "Base.MilitaryStorageBackpack" then return capacity(self, who) end
            return 84
        end
        local ori = index.hasRoomFor
        index.hasRoomFor = function(self, who, thing)
            if self:getContainingItem() == nil then return ori(self, who, thing) end
            if instanceof(thing, "InventoryItem") then thing = thing:getUnequippedWeight() end
            return thing + self:getContentsWeight() <= self:getEffectiveCapacity(who)
        end
    end)
end
local function hookVoid()
    TFC_InfiniteStorage_Enabled = true
    local ori = index.hasRoomFor
    index.hasRoomFor = function(self, who, thing)
        if TFC_InfiniteStorage_Enabled and who and self:getType() ~= "floor" then return true end
        return ori(self, who, thing)
    end
end
-- Unified Carts, ParkedRoom.lua: passes on exactly what it got; a cart on the floor is not blocked by the tile
local function modelCarts()
    local ori = index.hasRoomFor
    index.hasRoomFor = function(...)
        local self = (select(1, ...))
        local it = instanceof(self, "ItemContainer") and self:getContainingItem()
        if it and it:getFullType() == "Base.Cart" and it:getWorldItem() then
            self.blocked = false
        end
        return ori(...)
    end
end

local function realFile(name)
    local chunk, err = loadfile(REAL .. "/" .. name)
    check(chunk, name .. ": " .. tostring(err))
    return chunk
end
local function has(name)
    local f = REAL and io.open(REAL .. "/" .. name)
    if f then f:close() end
    return f ~= nil and f ~= false
end

local anruisi, void, carts = modelAnruisi, hookVoid, modelCarts
local function loadPatch()
    local chunk, err = loadfile(PATCH)
    check(chunk, err)
    return chunk()
end

local function onStart(fn)
    (isServer() and Events.OnServerStarted or Events.OnGameStart).Add(fn)
end

-- ---- cases, for the client and the server, with the models and then with the real files

local function cases(side, label)
    local where = label .. (side and " server: " or " client: ")
    local who = player()
    local function bag(contents, capacity) return container({ item = item("Base.Bag", 1), contents = contents, capacity = capacity }) end
    local function pack(contents) return container({ item = item("Base.MilitaryStorageBackpack", 1), contents = contents, capacity = 50 }) end
    local function crate(contents) return container({ contents = contents, capacity = 50 }) end

    -- the fault itself: without the patch a bag loses the unlimited storage, a crate keeps it
    newGame(side); void(); anruisi(); start()
    eq(bag(10, 10):hasRoomFor(who, 5), false, where .. "fault: a full bag is refused")
    eq(crate(50):hasRoomFor(who, 5), true, where .. "fault: a full crate is not")

    -- order 1 (the live server): Void Storage hooks while loading, AnruisiTown on top of it later
    newGame(side); void(); anruisi()
    local M = loadPatch(); start()
    eq(M.state, "AnruisiTown", where .. "order 1 is recognised")
    eq(M.voidBelow, true, where .. "Void Storage is in the captured function")
    check(logged("Void Storage is in the restored function"), where .. "logged")
    eq(bag(10, 10):hasRoomFor(who, 5), true, where .. "bag: unlimited again")
    eq(bag(10, 10):hasRoomFor(who, item("Base.Nails", 5)), true, where .. "bag: unlimited for an item")
    eq(pack(84):hasRoomFor(who, 5), true, where .. "backpack: unlimited too")
    eq(crate(50):hasRoomFor(who, 5), true, where .. "crate: as before")
    TFC_InfiniteStorage_Enabled = false
    eq(bag(10, 10):hasRoomFor(who, 5), false, where .. "Void Storage switched off: the game's answer for a bag")
    eq(pack(60):hasRoomFor(who, 5), true, where .. "backpack: AnruisiTown's 84")
    eq(pack(84):hasRoomFor(who, 5), false, where .. "backpack: AnruisiTown's limit")
    eq(crate(50):hasRoomFor(who, 5), false, where .. "crate: the game's answer")

    -- Void Storage hooks only at OnInitGlobalModData: still below our function
    newGame(side); Events.OnInitGlobalModData.Add(hookVoid); anruisi()
    M = loadPatch(); start()
    eq(M.state, "AnruisiTown", where .. "late hook is recognised")
    eq(M.voidBelow, true, where .. "late hook is captured")
    eq(bag(10, 10):hasRoomFor(who, 5), true, where .. "late hook: bag unlimited")

    -- another mod wraps between loading and OnInitGlobalModData: two of our layers, Void Storage is still found
    newGame(side); void(); anruisi()
    M = loadPatch()
    local below = index.hasRoomFor
    index.hasRoomFor = function(...) return below(...) end
    start()
    eq(M.state, "AnruisiTown", where .. "two layers: recognised")
    eq(M.voidBelow, true, where .. "two layers: Void Storage is found")
    eq(bag(10, 10):hasRoomFor(who, 5), true, where .. "two layers: bag unlimited")

    -- Void Storage says it is on, but its hook is not there: warned, and the bag gets the game's answer
    newGame(side); TFC_InfiniteStorage_Enabled = true; anruisi()
    M = loadPatch(); start()
    eq(M.state, "AnruisiTown", where .. "Void Storage without its hook: recognised")
    eq(M.voidBelow, false, where .. "Void Storage without its hook: noticed")
    check(logged("WARNING: Void Storage is NOT in the restored function"), where .. "and logged")
    eq(bag(10, 10):hasRoomFor(who, 5), false, where .. "Void Storage without its hook: the game answers")

    -- our file before AnruisiTown's: nothing to repair yet, which is said
    newGame(side); void()
    M = loadPatch(); anruisi(); start()
    eq(M.state, "none", where .. "too early: recognised")
    check(logged("WARNING: AnruisiTown has not replaced hasRoomFor"), where .. "too early: logged")

    -- order 2: Void Storage on top of AnruisiTown; it answers itself and must stay on top
    newGame(side); anruisi(); onStart(hookVoid)
    M = loadPatch(); start()
    eq(M.state, "above", where .. "order 2 is recognised")
    eq(M.fixed, nil, where .. "order 2: nothing replaced")
    eq(bag(10, 10):hasRoomFor(who, 5), true, where .. "order 2: bag unlimited")
    eq(pack(84):hasRoomFor(who, 5), true, where .. "order 2: backpack unlimited")

    -- Void Storage slips in just before AnruisiTown, where it cannot be reached: said, not guessed
    newGame(side); onStart(hookVoid); anruisi()
    M = loadPatch(); start()
    eq(M.state, "between", where .. "a mod in between is recognised")
    check(logged("WARNING: another mod wrapped hasRoomFor"), where .. "and logged")
    eq(crate(50):hasRoomFor(who, 5), true, where .. "in between: crates as before")

    -- no Void Storage: a bag gets the game's rules back, also where AnruisiTown allows more
    newGame(side); anruisi()
    M = loadPatch(); start()
    eq(M.state, "AnruisiTown", where .. "alone: recognised")
    eq(M.voidBelow, nil, where .. "alone: Void Storage is not looked for")
    eq(bag(5, 10):hasRoomFor(who, 5), true, where .. "alone: room in the bag")
    eq(bag(6, 10):hasRoomFor(who, 5), false, where .. "alone: no room in the bag")
    local blocked = bag(0, 10); blocked.blocked = true
    eq(blocked:hasRoomFor(who, 5), false, where .. "alone: the game's other rules count for a bag")
    eq(pack(60):hasRoomFor(who, 5), true, where .. "alone: backpack 84")
    eq(crate(46):hasRoomFor(who, 5), false, where .. "alone: crate")
    check(not logged("WARNING"), where .. "alone: no warning")

    -- Unified Carts below: its answer for a parked cart is back
    newGame(side); carts(); anruisi()
    M = loadPatch(); start()
    eq(M.state, "AnruisiTown", where .. "carts: recognised")
    local parked = item("Base.Cart", 20, true)
    local cart = container({ item = parked, contents = 30, capacity = 50, blocked = true })
    if carts == modelCarts then
        eq(cart:hasRoomFor(who, 5), true, where .. "carts: the parked cart is asked by Unified Carts")
    else
        cart.blocked = nil
        local seen
        local java = M.before
        check(java ~= nil, where .. "carts: captured")
        cart.contents = nil
        setmetatable(cart, { __index = function(_, k)
            if k == "contents" then seen = parked.weight return 30 end
            return index[k]
        end })
        eq(cart:hasRoomFor(who, 5), true, where .. "carts: room in the parked cart")
        eq(seen, 0, where .. "carts: its own weight is left out while the game answers")
        eq(parked.weight, 20, where .. "carts: and is back afterwards")
    end

    -- the event fires again without a new Lua state: AnruisiTown wraps once more
    newGame(side); void(); anruisi()
    M = loadPatch(); start(); start()
    eq(M.state, "AnruisiTown", where .. "second start")
    eq(bag(10, 10):hasRoomFor(who, 5), true, where .. "second start: bag unlimited")

    -- AnruisiTown absent, or present but no longer replacing the function
    newGame(side); activeMods.AnruisiTown = nil; void()
    local top = index.hasRoomFor
    loadPatch(); start()
    eq(index.hasRoomFor, top, where .. "absent: untouched")
    eq(#printed, 0, where .. "absent: silent")
    newGame(side)
    M = loadPatch(); start()
    eq(M.state, "none", where .. "AnruisiTown without its wrapper")
    eq(bag(6, 10):hasRoomFor(who, 5), false, where .. "and the game answers")
    newGame(side); index.hasRoomFor = nil
    M = loadPatch(); start()
    eq(M.state, "missing", where .. "no hasRoomFor: said, no error")
end

for _, side in ipairs({ false, true }) do cases(side, "models") end
local used = "models"
if has("MilitaryStorageBackpackCapacity.lua") then
    local trunk = has("AnruisiChinookTrunk.lua")
    getSandboxOptions = function() return nil end
    anruisi = function()
        if trunk then realFile("AnruisiChinookTrunk.lua")() end
        realFile("MilitaryStorageBackpackCapacity.lua")()
    end
    -- the engine logs an error for a method our probes lack, also when the author's pcall catches it
    local pcall0 = pcall
    pcall = function(...)
        local r = { pcall0(...) }
        check(r[1] or not tostring(r[2]):find("attempt to call method", 1, true), "a probe lacks a method: " .. tostring(r[2]))
        return unpack(r, 1, 4)
    end
    used = used .. ", real AnruisiTown"
    if has("TFC_VoidStorage_Shared.lua") then
        void = function() realFile("TFC_VoidStorage_Shared.lua")() end
        used = used .. ", real Void Storage"
    end
    if has("ParkedRoom.lua") then
        carts = function()
            UnifiedCarts = {
                isCart = function(it) return it:getFullType() == "Base.Cart" end,
                Weight = { light = {} }, Log = { debug = function() end, warn = function() end },
            }
            local require0 = require
            require = function() end
            realFile("ParkedRoom.lua")()
            require = require0
        end
        used = used .. ", real Unified Carts"
    end
    for _, side in ipairs({ false, true }) do cases(side, "real files") end
end
print = realPrint
print("anruisi_bag_room: OK (" .. used .. ")")
