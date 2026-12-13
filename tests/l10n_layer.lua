-- Regression tests for the 0.3.16 MZTL10n runtime localization layer: baked item names are
-- translated BEFORE ISInventoryPane groups its rows, results are memoised and preloaded,
-- providers are isolated, and the fallback scan redraws containers it changed late.
local LUA_ROOT = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = LUA_ROOT .. "/shared/?.lua;" .. LUA_ROOT .. "/client/?.lua;" .. package.path

local CJK = "\228\184\173" -- one Chinese character, only used as a CJK marker

local handlers = {}
Events = setmetatable({}, { __index = function(t, name)
    local entry = { Add = function(fn)
        handlers[name] = handlers[name] or {}
        table.insert(handlers[name], fn)
    end }
    rawset(t, name, entry)
    return entry
end })
local function fire(name, ...)
    for _, fn in ipairs(handlers[name] or {}) do fn(...) end
end

isClient = function() return true end
isServer = function() return false end
instanceof = function(item, class)
    if class == "Moveable" then return item._moveable == true end
    return class == "Food" and item._food == true
end

local textCalls = 0
local keyCalls = {}
local texts = {
    IGUI_MagazineTitle_GameZ = CJK .. "GameZ",
    Sandbox_StartMonth_option8 = CJK .. "8",
    Sandbox_StartMonth_option3 = CJK .. "3",
}
getTextOrNull = function(key)
    textCalls = textCalls + 1
    keyCalls[key] = (keyCalls[key] or 0) + 1
    return texts[key]
end
getText = function(key, a, b, c)
    textCalls = textCalls + 1
    if key == "IGUI_MagazineName" then return a .. ": " .. b .. " " .. c end
    if key == "IGUI_MagazineNameNoIssue" then return a .. ": " .. b end
    return key
end
local moveableCalls = 0
Translator = { getMoveableDisplayName = function(name)
    moveableCalls = moveableCalls + 1
    if name == "ValuTech Radio" then return CJK .. "Radio" end
    return name
end }

local timestamp = 0
getTimestampMs = function() timestamp = timestamp + 10000; return timestamp end

local function newItem(name, opts)
    opts = opts or {}
    local item = { _name = name, _moveable = opts.moveable, _food = opts.food, _md = opts.md or {}, renames = 0 }
    function item:getName() return self._name end
    function item:setName(n) self._name = n; self.renames = self.renames + 1 end
    function item:getModData() return self._md end
    function item:getFullType() return opts.full or "Base.Item" end
    function item:IsInventoryContainer() return false end
    function item:getScriptItem() return { getDisplayName = function() return "Magazine" end } end
    return item
end

local function newContainer(items)
    local c = { dirty = false }
    function c:getItems() return { size = function() return #items end, get = function(_, i) return items[i + 1] end } end
    function c:setDrawDirty(v) self.dirty = v end
    return c
end

local seenAtRefresh
ISInventoryPane = {}
function ISInventoryPane:refreshContainer()
    seenAtRefresh = {}
    local items = self.inventory:getItems()
    for i = 0, items:size() - 1 do
        seenAtRefresh[#seenAtRefresh + 1] = items:get(i):getName()
    end
end

dofile(LUA_ROOT .. "/shared/MZTL10n.lua")
dofile(LUA_ROOT .. "/shared/TimeScaleMealNameFix.lua")
dofile(LUA_ROOT .. "/client/TimeScaleLiteratureFix.lua")
dofile(LUA_ROOT .. "/client/TimeScaleMoveableNameFix.lua")
dofile(LUA_ROOT .. "/client/MZTL10nHook.lua")

local L = MZTL10n
local function order()
    local ids = {}
    for _, p in ipairs(L.providers) do ids[#ids + 1] = p.id end
    return table.concat(ids, ",")
end
assert(order() == "literature,moveable,meal", "provider order by priority: " .. order())

local function hasCJK(s) return s:find("[\228-\233]") ~= nil end
local function magazine()
    return newItem("GameZ: August 1987", { md = { literatureTitle = "IGUI_MagazineTitle_GameZ_8_1987" }, full = "Base.MagazineGameZ" })
end

-- 1) preload warms every month name before any item is seen
local inventory = newContainer({})
local player = { getInventory = function() return inventory end }
getSpecificPlayer = function(i) if i == 0 then return player end end
getPlayer = function() return player end
fire("OnGameStart")
assert((keyCalls.Sandbox_StartMonth_option3 or 0) == 1, "month names were not preloaded")

-- 2) names are final when the original refreshContainer reads them
local first, radio, meal, hammer = magazine(), newItem("ValuTech CustomName", { moveable = true }), newItem("Chicken Soup", { food = true }), newItem("Hammer")
local pane = { inventory = newContainer({ first, radio, meal, hammer }) }
local calls = textCalls
ISInventoryPane.refreshContainer(pane)
assert(seenAtRefresh[1] == CJK .. "GameZ: " .. CJK .. "8 1987", "magazine name: " .. seenAtRefresh[1])
assert(seenAtRefresh[2] == CJK .. "Radio", "moveable name: " .. seenAtRefresh[2])
assert(hasCJK(seenAtRefresh[3]), "meal still English at refresh: " .. seenAtRefresh[3])
assert(seenAtRefresh[4] == "Hammer", "untranslatable item must stay untouched")
assert(first.renames == 1 and hammer.renames == 0, "each translated item renamed exactly once")

-- 3) the pane hook is installed once even if the hook file is loaded again
dofile(LUA_ROOT .. "/client/MZTL10nHook.lua")
local before = L.stats.containers
ISInventoryPane.refreshContainer(pane)
assert(L.stats.containers == before + 1, "refreshContainer wrapped more than once")

-- 4) a copy of the same magazine and repeated refreshes cost no text lookups
local twin = magazine()
calls = textCalls
ISInventoryPane.refreshContainer({ inventory = newContainer({ twin, hammer }) })
assert(hasCJK(twin:getName()), "twin not translated")
assert(textCalls == calls, "memoised magazine title still called getText: " .. (textCalls - calls))
local mcalls = moveableCalls
ISInventoryPane.refreshContainer({ inventory = newContainer({ hammer, hammer, hammer }) })
assert(moveableCalls == mcalls, "memoised moveable lookup called Translator again")

-- 5) untranslatable titles are remembered as such
local mystery = newItem("Mystery Mag: May 1990", { md = { literatureTitle = "IGUI_MagazineTitle_Unknown_5_1990" }, full = "Base.MagazineMystery" })
ISInventoryPane.refreshContainer({ inventory = newContainer({ mystery }) })
calls = textCalls
ISInventoryPane.refreshContainer({ inventory = newContainer({ mystery }) })
assert(textCalls == calls, "failed lookup was retried")
assert(mystery:getName() == "Mystery Mag: May 1990", "untranslatable name must stay")

-- 6) fallback scan: a late English item is renamed and its container redrawn
local late = magazine()
inventory = newContainer({ late })
fire("OnRefreshInventoryWindowContainers", nil, "end")
assert(hasCJK(late:getName()), "fallback scan did not rename")
assert(inventory.dirty == true, "fallback scan did not mark the container dirty")

-- 7) names that already contain Chinese are never touched
local done = newItem(CJK .. "Magazine", { md = { literatureTitle = "IGUI_MagazineTitle_GameZ_8_1987" } })
ISInventoryPane.refreshContainer({ inventory = newContainer({ done }) })
assert(done.renames == 0, "CJK name was rewritten")

-- 8) a new MOD provider plugs in without touching the layer; a broken one is isolated
local translateCalls = 0
L.register({
    id = "test-mod", source = "mod:Example", priority = 5,
    match = function(item, name) return name:match("^Example (%w+)$") end,
    translate = function(item, name, key) translateCalls = translateCalls + 1; return CJK .. key end,
})
L.register({
    id = "test-broken", source = "patch:broken", priority = 1,
    match = function() error("boom") end,
    translate = function() return "never" end,
})
local ex1, ex2 = newItem("Example Widget"), newItem("Example Widget")
ISInventoryPane.refreshContainer({ inventory = newContainer({ ex1, ex2, magazine() }) })
assert(ex1:getName() == CJK .. "Widget" and ex2:getName() == CJK .. "Widget", "mod provider did not rename")
assert(translateCalls == 1, "mod provider result was not memoised: " .. translateCalls)

-- 9) the memo is bounded
local small = L.register({
    id = "test-small", source = "patch:small", priority = 90, cacheLimit = 3,
    match = function(item, name) return name end,
    translate = function() return nil end,
})
for i = 1, 20 do L.fixItem(newItem("Item " .. i)) end
assert(small.count <= 3, "memo grew past its limit: " .. small.count)

-- 10) report exposes per-provider counters
local report = L.report()
assert(#report.providers == 6 and report.renamed > 0, "report incomplete")

-- 11) a provider registered after the game-start preload is still preloaded
local latePreloaded = 0
L.register({
    id = "test-late", source = "patch:late", priority = 95,
    match = function() return nil end, translate = function() return nil end,
    preload = function() latePreloaded = latePreloaded + 1 end,
})
assert(latePreloaded == 1, "late provider was not preloaded")

-- 12) a huge container is capped per refresh instead of stalling the frame
local savedMax, savedPrint = L.MAX_ITEMS, print
L.MAX_ITEMS = 2
print = function() end
local bulk = { newItem("Example A"), newItem("Example B"), newItem("Example C") }
L.fixContainer(newContainer(bulk))
print = savedPrint
L.MAX_ITEMS = savedMax
assert(bulk[1].renames == 1 and bulk[2].renames == 1 and bulk[3].renames == 0, "item cap not applied")
assert(L.stats.capped == 1, "cap not counted")

print("L10N_LAYER_TEST_OK providers=" .. #L.report().providers)
