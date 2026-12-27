-- Floor Attack Highlight Fix: targets without a human visual are skipped instead of failing.
local root = arg[1] or "mods/MyZombieTweaks/common/media/lua"
local handlers = {}
local function event(name)
    handlers[name] = {}
    return {
        Add = function(f) table.insert(handlers[name], f) end,
        Remove = function(f)
            for i = #handlers[name], 1, -1 do
                if handlers[name][i] == f then table.remove(handlers[name], i) end
            end
        end,
    }
end
Events = { OnGameBoot = event("OnGameBoot"), OnGameStart = event("OnGameStart") }
local function fire(name) for _, f in ipairs(handlers[name]) do f() end end

function instanceof(o, class) return type(o) == "table" and o.class == class end
local function realMethod(v)
    assert(v.class == "HumanVisual", "Expected a method call but got a function call")
    return v.model
end
local methods = { getModelScript = realMethod }
zombie = { core = { skinnedmodel = { visual = { HumanVisual = { class = "HV" } } } } }
__classmetatables = { HV = { __index = methods } }

-- without the mod: nothing happens
dofile(root .. "/client/MZTFloorHighlightGuard.lua")
fire("OnGameBoot")
assert(#handlers.OnGameStart == 0)

local captured
local function init() captured = methods.getModelScript end
FloorAttackHighlightFix = { events = { OnGameStart = init } }
Events.OnGameStart.Add(init)
fire("OnGameBoot")
fire("OnGameBoot") -- twice must not wrap twice
assert(#handlers.OnGameStart == 1, "one handler")
fire("OnGameStart")
assert(captured({ class = "HumanVisual", model = "MaleBody" }) == "MaleBody")
assert(captured({ class = "AnimalVisual" }) == nil, "a creature is skipped")
assert(methods.getModelScript == realMethod, "original restored")
-- a failing init must also restore it
FloorAttackHighlightFix.events.OnGameStart = function() error("boom") end
Events.OnGameStart.Remove(MZTFloorHighlightGuard.handler)
MZTFloorHighlightGuard.install()
fire("OnGameStart")
assert(methods.getModelScript == realMethod)
print("floor highlight guard tests passed")
