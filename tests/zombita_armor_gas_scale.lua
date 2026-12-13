local path = "mods/MyZombieTweaks/common/media/lua/server/MZTZombitaArmorGasScale.lua"

local function near(a, b)
    return math.abs(a - b) < 1e-9
end

local function reset()
    _G.MZTZombitaArmorGasScaleInstalled = nil
    _G.ZArmor = nil
    package.loaded["ZArmor_Core"] = nil
    package.preload["ZArmor_Core"] = nil
end

-- Scenario 1: Zombita Armor not loaded -> no-op, no error, no global created.
do
    reset()
    assert(loadfile(path))()
    assert(_G.ZArmor == nil, "must not create ZArmor when Zombita Armor is absent")
end

-- Fake of ZArmor_Core: entry() resolves a fresh copy once, then returns the cached copy.
local resolveCount
local function installFakeCore()
    resolveCount = 0
    package.preload["ZArmor_Core"] = function()
        local cache = {}
        local source = {
            [1] = { gasUsage = 0.2, delta = 4, category = "protectionHeavy" },
            [2] = { gasUsage = 0.4, delta = 3 },
            [3] = { delta = 1 },
        }
        _G.ZArmor = {
            entry = function(vehicle, partId, model)
                local index = model
                if not source[index] then return nil end
                if not cache[index] then
                    resolveCount = resolveCount + 1
                    local copy = {}
                    for k, v in pairs(source[index]) do copy[k] = v end
                    cache[index] = copy
                end
                return cache[index]
            end,
            clearCache = function() cache = {} end,
        }
        return true
    end
end

-- Scenario 2: scales gasUsage to 1/10 once, keeps the cached identity, leaves other fields alone.
do
    reset()
    installFakeCore()
    assert(loadfile(path))()
    assert(type(ZArmor) == "table", "ZArmor should be loaded through require")

    local a = ZArmor.entry({}, "ZArmorDoorFrontLeft", 1)
    assert(near(a.gasUsage, 0.02), "heavy 0.2 -> 0.02, got " .. tostring(a.gasUsage))
    assert(a.delta == 4 and a.category == "protectionHeavy", "other fields must stay untouched")

    local again = ZArmor.entry({}, "ZArmorDoorFrontLeft", 1)
    assert(again == a, "must keep returning the cached copy")
    assert(near(again.gasUsage, 0.02), "must not scale again on cached copy, got " .. tostring(again.gasUsage))
    for _ = 1, 50 do ZArmor.entry({}, "x", 1) end
    assert(near(ZArmor.entry({}, "x", 1).gasUsage, 0.02), "repeated calls must not compound")
    assert(resolveCount == 1, "underlying entry should resolve once")

    local b = ZArmor.entry({}, "ZArmorDoorFrontRight", 2)
    assert(near(b.gasUsage, 0.04), "reinforced 0.4 -> 0.04")

    local c = ZArmor.entry({}, "p", 3)
    assert(c.gasUsage == nil, "entry without gasUsage stays without")
    assert(ZArmor.entry({}, "p", 99) == nil, "unknown entry passes through as nil")
end

-- Scenario 3: after clearCache() a fresh copy is scaled again (once).
do
    reset()
    installFakeCore()
    assert(loadfile(path))()
    local a = ZArmor.entry({}, "p", 1)
    assert(near(a.gasUsage, 0.02))
    ZArmor.clearCache()
    local b = ZArmor.entry({}, "p", 1)
    assert(b ~= a, "clearCache should give a new copy")
    assert(near(b.gasUsage, 0.02), "new copy scaled once, got " .. tostring(b.gasUsage))
    assert(resolveCount == 2)
end

-- Scenario 4: installing twice must not wrap twice.
do
    reset()
    installFakeCore()
    assert(loadfile(path))()
    local wrapped = ZArmor.entry
    assert(loadfile(path))()
    assert(ZArmor.entry == wrapped, "second load must be a no-op")
    assert(near(ZArmor.entry({}, "p", 1).gasUsage, 0.02))
end

-- Scenario 5: a summed usage like Zombita's extraGas sees 1/10 of the sandbox total.
do
    reset()
    installFakeCore()
    assert(loadfile(path))()
    local usage = 0
    for _, model in ipairs({ 1, 1, 2, 2 }) do
        usage = usage + (ZArmor.entry({}, "p", model).gasUsage or 0)
    end
    assert(near(usage, (0.2 + 0.2 + 0.4 + 0.4) / 10), "summed usage should be 1/10, got " .. tostring(usage))
end

print("zombita_armor_gas_scale: all assertions passed")
