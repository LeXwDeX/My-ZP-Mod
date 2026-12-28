--[[
MZTAnruisiBagRoom - AnruisiTown (Workshop 3659676359) next to mods that already
answer "is there room in this bag?".

AnruisiTown's shared/MilitaryStorageBackpackCapacity.lua replaces
ItemContainer.hasRoomFor at OnGameStart (client) / OnServerStarted (server). It
wants to change one item, Base.MilitaryStorageBackpack, but for every container
that belongs to an item it compares weights itself and never asks the function
that was there before. Whatever that function did for bags and carts is lost:
the unlimited storage of Void Storage (TFC_VoidStorageMod), the parked cart of
Unified Carts and the game's own rules.

Here a bag is answered by the earlier function again. The military backpack has
room when either the earlier function or AnruisiTown says so. A container
without an item takes the same way as before.

The order of the wrappers is tested, not assumed. `floor` is our own function,
put below AnruisiTown's before the event: it passes every call on and answers
only our test object. When all handlers have run, two questions with that test
object show how the functions lie on each other:
  bag probe        does a bag end at AnruisiTown?      no: a mod above it answers
                                                       for bags itself, or it did
                                                       not replace anything
  container probe  does it lead to `floor`?            no: a mod in between, which
                                                       cannot be reached from here
Only yes/yes is changed; everything else is left alone and logged. A mod that
sits next to AnruisiTown's function, has a rule for its own bags only and
passes the rest on answers neither probe and is not noticed: its rule would be
lost for bags. No enabled mod does that (2026-12-23).

Our handler runs after AnruisiTown's because the game loads the mods' Lua files
in mod order (LuaManager.LoadDirBase) and MyZombieTweaks is the last mod. If it
ever ran first, the bag probe finds no AnruisiTown and a warning is logged.
Loaded on both sides. Without AnruisiTown nothing is installed.
]]--

MZTAnruisiBagRoom = MZTAnruisiBagRoom or {}
local M = MZTAnruisiBagRoom

local LOG = "[MyZombieTweaks] "
local MOD_ID = "AnruisiTown"
local BACKPACK = "Base.MilitaryStorageBackpack"

if getActivatedMods and not getActivatedMods():contains(MOD_ID) then return M end

local REACHED = "mzt:floor"      -- answer of `floor` to a probe

-- The probes are plain Lua tables with the methods the wrappers ask for. The bag
-- and the container probe never get to a Java method: `floor` answers them.
local probePlayer = {
    getInventory = function() return nil end,
    hasTrait = function() return false end,
}
local probeItem = {
    getFullType = function() return "MZT.Probe" end,
    getWorldItem = function() return nil end,
}
local weighed = false            -- a wrapper compared weights itself

local function newProbe(item)
    return {
        getContainingItem = function() return item end,
        getType = function() return "mzt_probe" end,
        getParent = function() return nil end,
        getVehiclePart = function() return nil end,      -- asked by AnruisiChinookTrunk.lua (since 2026-12-28)
        getContentsWeight = function() weighed = true return 0 end,
        getCapacityWeight = function() weighed = true return 0 end,
        getEffectiveCapacity = function() return 0 end,
        getCapacity = function() return 0 end,
    }
end
local containerProbe = newProbe(nil)
local bagProbe = newProbe(probeItem)
local voidProbe = newProbe(probeItem)       -- not answered by `floor`: only Void Storage says yes

local function methods()
    if type(__classmetatables) ~= "table" or ItemContainer == nil then return nil end
    local meta = __classmetatables[ItemContainer.class]
    local index = meta and meta.__index
    if not index or not index.hasRoomFor then return nil end
    return index
end

-- Puts `floor` on top of what is there now. Called while the files load and
-- again at OnInitGlobalModData, which comes before OnGameStart /
-- OnServerStarted, so that a mod that wraps late still lies below it.
local function lay()
    local index = methods()
    if not index then return false end
    local top = index.hasRoomFor
    if top == M.floor then return true end
    local function floor(container, ...)
        if container == containerProbe or container == bagProbe then return REACHED end
        return top(container, ...)
    end
    M.before, M.floor = top, floor
    index.hasRoomFor = floor
    return true
end
M.lay = lay

-- "AnruisiTown", "above", "between" or "none" (see the top of the file)
local function order(fn)
    weighed = false
    local ok, answer = pcall(fn, bagProbe, probePlayer, 1)
    if not ok then return "error", answer end
    if answer == REACHED then return "none" end
    if not weighed then return "above" end
    ok, answer = pcall(fn, containerProbe, probePlayer, 1)
    if not ok then return "error", answer end
    if answer ~= REACHED then return "between" end
    return "AnruisiTown"
end
M.order = order

local NOT_CHANGED = {
    none = "WARNING: AnruisiTown has not replaced hasRoomFor (changed by an update, or MyZombieTweaks is not the last mod), nothing repaired",
    above = "another mod answers for bags above AnruisiTown, nothing changed",
    between = "WARNING: another mod wrapped hasRoomFor just before AnruisiTown, bags keep AnruisiTown's limit",
}

local function install()
    local index = methods()
    if not index or not M.floor then
        M.state = "missing"
        print(LOG .. "AnruisiTown bag room NOT repaired: ItemContainer.hasRoomFor not found")
        return
    end
    local anruisi = index.hasRoomFor
    if M.fixed and anruisi == M.fixed then return end
    local state, err = order(anruisi)
    M.state = state
    if state ~= "AnruisiTown" then
        print(LOG .. "AnruisiTown bag room: " .. (NOT_CHANGED[state] or ("WARNING: not repaired: " .. tostring(err))))
        return
    end

    -- Calls are passed on with exactly the arguments they came with: a Java
    -- method refuses one too many, even nil.
    local before = M.before
    local function hasRoomFor(container, ...)
        local item = container:getContainingItem()
        if item == nil then return anruisi(container, ...) end
        local room = before(container, ...)
        if room or item:getFullType() ~= BACKPACK then return room end
        return anruisi(container, ...)
    end
    M.fixed = hasRoomFor
    index.hasRoomFor = hasRoomFor
    print(LOG .. "AnruisiTown bag room: bags and carts are asked the way they were before AnruisiTown again")

    -- Without Void Storage this probe reaches Java, which refuses a table
    if TFC_InfiniteStorage_Enabled then
        local ok, answer = pcall(before, voidProbe, probePlayer, 1)
        M.voidBelow = ok and answer == true
        print(LOG .. (M.voidBelow and "AnruisiTown bag room: Void Storage is in the restored function"
            or "AnruisiTown bag room: WARNING: Void Storage is NOT in the restored function, bags keep the game's limit"))
    end
end
M.install = install

lay()
if Events then
    if Events.OnInitGlobalModData and Events.OnInitGlobalModData.Add then Events.OnInitGlobalModData.Add(lay) end
    local ready = Events.OnGameStart
    if isServer and isServer() then ready = Events.OnServerStarted end
    if ready and ready.Add then ready.Add(install) end
end

return M
