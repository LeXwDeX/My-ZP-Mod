-- Regression tests for MZTAreaTasksRemoveOre (Area Tasks "Remove Mineral Deposit").
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTAreaTasksRemoveOre.lua"

-- ---- game / Area Tasks stubs -------------------------------------------------
ItemTag = { PICK_AXE = "PICK_AXE", STONE_MAUL = "STONE_MAUL", SLEDGEHAMMER = "SLEDGEHAMMER", CLUB_HAMMER = "CLUB_HAMMER", HAMMER = "HAMMER" }

function getText(key) return key end

local activeMods = { AreaTasks = true }
function getActivatedMods()
    return { contains = function(_, id) return activeMods[id] == true end }
end

local function newItem(tags, opts)
    opts = opts or {}
    return {
        isBroken = function() return opts.broken == true end,
        hasTag = function(_, t) return tags[t] == true end,
        getCondition = function() return opts.condition or 10 end,
    }
end

local function newOre(live)
    local ore = { index = live and 0 or -1, square = { name = "sq" } }
    function ore:getObjectIndex() return self.index end
    function ore:getSquare() return self.square end
    return ore
end

local squares = {}
function getCell()
    return { getGridSquare = function(_, x, y, z) return squares[x .. "," .. y .. "," .. z] end }
end
local function putOre(x, y, z, ore)
    squares[x .. "," .. y .. "," .. z] = { getOre = function() return ore end }
end

local pickAxe = newItem({ PICK_AXE = true })
local plainHammer = newItem({ HAMMER = true })
local brokenMaul = newItem({ STONE_MAUL = true }, { broken = true })

local function newPlayer(inventoryItems, primary)
    return {
        getPrimaryHandItem = function() return primary end,
        getInventory = function()
            return {
                getBestEvalRecurse = function(_, pred, cmp)
                    local best
                    for _, it in ipairs(inventoryItems) do
                        if pred(it) and (not best or cmp(it, best) > 0) then best = it end
                    end
                    return best
                end,
            }
        end,
    }
end

local registered = {}
local queueState = { queue = {}, walkAdds = false }
local equipCalls, sequenceCalls, walkResult = {}, {}, true
local function installStubs(apiVersion)
    registered = {}
    equipCalls, sequenceCalls = {}, {}
    walkResult = true
    AreaTasks = {
        API_VERSION = apiVersion,
        registerTask = function(def) registered[#registered + 1] = def; return def end,
        queueEquipWeapon = function(_, item, primary, twoHands) equipCalls[#equipCalls + 1] = { item, primary, twoHands } end,
        queueActionSequence = function(job, target, action, prepare)
            local ok, status, path_ = prepare()
            sequenceCalls[#sequenceCalls + 1] = { job = job, target = target, action = action, ok = ok, status = status }
            return ok, status, path_
        end,
    }
    package.loaded["AreaTasks/API"] = true
    package.loaded["TimedActions/ISTimedActionQueue"] = true
    package.loaded["TimedActions/ISPickAxeGroundCoverItem"] = true
    package.loaded["luautils"] = true
    queueState.queue, queueState.walkAdds = {}, false
    ISTimedActionQueue = { getTimedActionQueue = function() return queueState end }
    ISPickAxeGroundCoverItem = { new = function(_, player, ore) return { player = player, item = ore } end }
    luautils = { walkAdj = function()
        if walkResult and queueState.walkAdds then queueState.queue[#queueState.queue + 1] = { walk = true } end
        return walkResult
    end }
    _G.MZTAreaTasksRemoveOre = nil
end

local function load(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    chunk()
end

function isServer() return false end
function isClient() return true end

-- 1. server side: nothing registered
installStubs(1)
function isServer() return true end
function isClient() return false end
load("server")
assertEq(#registered, 0, "server does not register")
function isServer() return false end
function isClient() return true end

-- 2. Area Tasks absent / wrong API version: no error, nothing registered
installStubs(1)
AreaTasks = nil
package.loaded["AreaTasks/API"] = nil
load("absent")
assertEq(_G.MZTAreaTasksRemoveOre, nil, "absent: no module table")

installStubs(2)
load("api v2")
assertEq(#registered, 0, "unsupported API version registers nothing")

-- 2b. Area Tasks installed but not activated: never even requires it
installStubs(1)
activeMods = {}
local required = 0
package.loaded["AreaTasks/API"] = nil
package.preload["AreaTasks/API"] = function() required = required + 1; return true end
load("inactive")
assertEq(required, 0, "inactive mod is not required")
assertEq(#registered, 0, "inactive mod registers nothing")
package.preload["AreaTasks/API"] = nil
activeMods = { AreaTasks = true }

-- 3. normal registration, once only
installStubs(1)
load("api v1")
assertEq(#registered, 1, "one task registered")
load("again")
assertEq(#registered, 1, "loading twice does not register twice")
local def = registered[1]
assertEq(def.id, "mzt.removeOre", "task id")
assertEq(def.textKey, "ContextMenu_Remove_Ore", "vanilla menu label key")
assertEq(def.descriptionKey, "IGUI_MZT_AT_RemoveOreDescription", "description key")
assertEq(def.onSelected, nil, "registerTask supplies onSelected")
assertEq(def.category, nil, "top-level task")

-- 4. isAvailable: tool detection
local ok, reason = def.isAvailable(newPlayer({}, nil))
assertEq(ok, false, "no tool -> unavailable")
assertEq(reason, "IGUI_MZT_AT_RequiresOreTool", "missing tool reason")
ok = def.isAvailable(newPlayer({ plainHammer, brokenMaul }, nil))
assertEq(ok, false, "plain hammer and broken maul do not count")
ok = def.isAvailable(newPlayer({ pickAxe }, nil))
assertEq(ok, true, "pickaxe in inventory")
ok = def.isAvailable(newPlayer({}, pickAxe))
assertEq(ok, true, "pickaxe in hand")
local sledge = newItem({ SLEDGEHAMMER = true })
local club = newItem({ CLUB_HAMMER = true })
local maul = newItem({ STONE_MAUL = true })
assertEq(def.isAvailable(newPlayer({ sledge }, nil)), true, "sledgehammer")
assertEq(def.isAvailable(newPlayer({ club }, nil)), true, "club hammer")
assertEq(def.isAvailable(newPlayer({ maul }, nil)), true, "stone maul")

-- 5. collectTargets stays inside bounds and skips dead/missing ores
squares = {}
putOre(10, 10, 0, newOre(true))
putOre(11, 10, 0, newOre(false))
putOre(12, 10, 0, newOre(true))
putOre(13, 10, 0, newOre(true))
squares["10,11,0"] = { getOre = function() return nil end }
local targets = def.collectTargets(nil, { x1 = 10, y1 = 10, x2 = 12, y2 = 11, z = 0 })
assertEq(#targets, 2, "two live ores inside bounds")
assertEq(targets[1].x, 10, "target x")
assertEq(targets[2].x, 12, "target x")
assertEq(targets[1].z, 0, "target z")

-- 6. resolveTarget
assertTrue(def.resolveTarget(nil, { x = 10, y = 10, z = 0 }) ~= nil, "live ore resolves")
assertEq(def.resolveTarget(nil, { x = 11, y = 10, z = 0 }), nil, "removed ore is stale")
assertEq(def.resolveTarget(nil, { x = 99, y = 99, z = 0 }), nil, "missing square is stale")

-- 7. queueTarget
local ore = newOre(true)
local player = newPlayer({ pickAxe }, nil)
local job = { playerObj = player }
local r1, r2, r3 = def.queueTarget(job, { x = 10, y = 10, z = 0 }, ore)
assertEq(r1, true, "queued")
assertEq(r3, nil, "no path action when walkAdj queued nothing (already adjacent)")
assertEq(sequenceCalls[1].action.pickAxe, pickAxe, "native action bound to chosen tool")
assertEq(sequenceCalls[1].action.item, ore, "native action targets the ore")
assertEq(#equipCalls, 1, "tool equipped")
assertEq(equipCalls[1][1], pickAxe, "equips the pickaxe")
assertEq(equipCalls[1][2], true, "primary hand")
assertEq(equipCalls[1][3], true, "both hands")

equipCalls = {}
def.queueTarget({ playerObj = newPlayer({}, pickAxe) }, { x = 10, y = 10, z = 0 }, ore)
assertEq(#equipCalls, 0, "already equipped tool is not re-equipped")

queueState.walkAdds = true
local p1, _, p3 = def.queueTarget(job, { x = 10, y = 10, z = 0 }, ore)
assertEq(p1, true, "queued with walk")
assertTrue(p3 ~= nil and p3.walk == true, "pathAction is the queued walk action")
queueState.walkAdds = false
queueState.queue = {}

equipCalls = {}
walkResult = false
local u1, u2 = def.queueTarget(job, { x = 10, y = 10, z = 0 }, ore)
assertEq(u1, false, "unreachable not queued")
assertEq(u2, "unreachable", "unreachable status")
assertEq(#equipCalls, 0, "nothing equipped after a failed walk")
walkResult = true

local b1, b2, b3 = def.queueTarget({ playerObj = newPlayer({}, nil) }, { x = 10, y = 10, z = 0 }, ore)
assertEq(b1, false, "no tool not queued")
assertEq(b2, "blocked", "no tool blocks the job")
assertEq(b3, "IGUI_MZT_AT_RequiresOreTool", "no tool message")

-- 8. classifyCancellation
local c1, c2 = def.classifyCancellation({ playerObj = newPlayer({}, nil) }, {}, { pickAxe = pickAxe }, {})
assertEq(c1, "blocked", "tool lost -> blocked")
assertEq(c2, "IGUI_MZT_AT_RequiresOreTool", "tool lost message")
local d1 = def.classifyCancellation({ playerObj = newPlayer({ pickAxe }, nil) }, {}, { pickAxe = brokenMaul }, {})
assertEq(d1, "retry", "broken tool with replacement -> retry")
local e1 = def.classifyCancellation({ playerObj = newPlayer({ pickAxe }, nil) }, {}, { pickAxe = pickAxe }, {})
assertEq(e1, nil, "otherwise worker default")

print("AREA_TASKS_REMOVE_ORE_TEST_OK")
