-- Regression tests for the 0.3.48 event-driven localization: with the Java agent (MZTNative) names the engine
-- writes are solved once through the providers, handed back to the agent, and the 2 s scan becomes a 30 s fallback.
local LUA_ROOT = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = LUA_ROOT .. "/shared/?.lua;" .. LUA_ROOT .. "/client/?.lua;" .. package.path
local CJK = "\228\184\173"

local client = true
isClient = function() return client end
isServer = function() return false end
local now = 0
getTimestampMs = function() return now end

local function newItem(name, container)
    local item = { _name = name, container = container, renames = 0 }
    function item:getName() return self._name end
    function item:getDisplayName() return self._name end
    function item:setName(n) self._name = n; self.renames = self.renames + 1 end
    function item:getContainer() return self.container end
    function item:IsInventoryContainer() return false end
    return item
end
local function newContainer(items)
    local c = { dirty = 0, reads = 0 }
    function c:getItems() self.reads = self.reads + 1; return { size = function() return #items end, get = function(_, i) return items[i + 1] end } end
    function c:setDrawDirty() self.dirty = self.dirty + 1 end
    return c
end

local function load(withNative)
    local handlers = {}
    Events = setmetatable({}, { __index = function(t, name)
        local entry = { Add = function(fn) handlers[name] = handlers[name] or {}; table.insert(handlers[name], fn) end }
        rawset(t, name, entry)
        return entry
    end })
    ISInventoryPane = { refreshContainer = function() end }
    MZTL10n = nil
    local native = { queue = {}, memo = {}, prepared = 0 }
    MZTNative = withNative and {
        prepare = function() native.prepared = native.prepared + 1; return true end,
        poll = function()
            local n = table.remove(native.queue, 1)
            if n then return n[1], n[2] end
        end,
        remember = function(item, raw, text) native.memo[raw] = text or false end,
    } or nil
    dofile(LUA_ROOT .. "/shared/MZTL10n.lua")
    package.loaded["MZTL10n"] = true
    dofile(LUA_ROOT .. "/client/MZTL10nHook.lua")
    local calls = { translate = 0 }
    MZTL10n.register({ id = "t", match = function(_, name) return name:match("^Mag (%w+)$") end,
        translate = function(_, _, key) calls.translate = calls.translate + 1; return CJK .. key end })
    local function fire(name, ...) for _, fn in ipairs(handlers[name] or {}) do fn(...) end end
    return native, fire, calls, handlers
end

-- 1) queue -> providers -> remembered; container redrawn
local native, fire = load(true)
assert(native.prepared == 1, "English names must be read while Lua loads for a server connection")
local bag = newContainer({})
local a, b, c, d = newItem("Mag A", bag), newItem("Plain", bag), newItem("Mag C", bag), newItem("Mag D", bag)
native.queue = { { a, "Mag A" }, { b, "Plain" }, { c, "Mag Old" }, { d, "Mag D" } }
fire("OnTick")
assert(a._name == CJK .. "A" and native.memo["Mag A"] == CJK .. "A", "solved name must be handed back")
assert(native.memo["Plain"] == false and b.renames == 0, "a name without translation is remembered as such")
assert(c.renames == 0 and native.memo["Mag Old"] == nil, "a name that changed since it was queued is left alone")
assert(d._name == CJK .. "D" and bag.dirty == 2, "each renamed item redraws its container")

-- 2) bounded work per tick, broken items isolated
local broken = newItem("Mag X", bag); broken.getDisplayName = function() error("boom") end
native.queue = { { broken, "Mag X" } }
for i = 1, 100 do native.queue[#native.queue + 1] = { newItem("Mag " .. i, bag), "Mag " .. i } end
fire("OnTick")
assert(#native.queue == 61, "at most 40 names per tick, left " .. #native.queue)

-- 3) names solved by a pane refresh are handed back too
ISInventoryPane.refreshContainer({ inventory = newContainer({ newItem("Mag Pane") }) })
assert(native.memo["Mag Pane"] == CJK .. "Pane", "pane rename not remembered")

-- 4) the scan runs every 30 s with the agent, every 2 s without it or in single player
local function scans(withNative, isNetworkClient)
    client = isNetworkClient
    now = 100000
    local _, f = load(withNative)
    local inventory = newContainer({})
    getSpecificPlayer = function(i) if i == 0 then return { getInventory = function() return inventory end } end end
    getPlayer = getSpecificPlayer
    for _ = 1, 60 do now = now + 1000; f("OnRefreshInventoryWindowContainers", nil, "end") end
    client = true
    return inventory.reads
end
assert(scans(true, true) == 2, "with agent: " .. scans(true, true))
assert(scans(false, true) == 30, "without agent: " .. scans(false, true))
assert(scans(true, false) == 30, "single player: " .. scans(true, false))

-- 5) no agent: no OnTick work at all; single player never polls
local _, _, _, handlers = load(false)
assert(handlers.OnTick == nil, "OnTick registered without the agent")
client = false
native, fire = load(true)
native.queue = { { newItem("Mag A"), "Mag A" } }
fire("OnTick")
assert(#native.queue == 1 and native.prepared == 0, "single player must not use the agent")
client = true

-- 6) one provider with memo = false switches the remembering off, renaming still works
native, fire = load(true)
MZTL10n.register({ id = "dynamic", memo = false, match = function() return nil end, translate = function() return nil end })
local e = newItem("Mag E", bag)
native.queue = { { e, "Mag E" }, { newItem("Plain", bag), "Plain" } }
fire("OnTick")
assert(e._name == CJK .. "E" and native.memo["Mag E"] == nil and native.memo["Plain"] == nil, "memo = false must keep results out of the agent")

print("L10N_NATIVE_TEST_OK")