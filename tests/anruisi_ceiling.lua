-- MZTAnruisiCeiling: the helicopter never reaches map level 32, from any take-off height and frame rate.
-- arg[1]: folder with the real Flight.lua of AnruisiTown (optional, a model of the same functions without it).
local function check(ok, msg) if not ok then error("ASSERTION FAILED: " .. msg, 2) end end
local PATCH = "mods/MyZombieTweaks/common/media/lua/client/MZTAnruisiCeiling.lua"

function isServer() return false end
Events = setmetatable({}, { __index = function() return { Add = function() end } end })
local realRequire, Flight = require, nil
local file = arg and arg[1] and arg[1] .. "/Flight.lua"
local real = file and io.open(file)
if real then real:close() end

local function load()
    AnruisFlight = {}
    if real then
        require = function() return {} end
        Flight = dofile(file)
    else
        Flight = { MAX_HEIGHT = 6.94, HIGH_MAX_HEIGHT = 40.82 }
        function Flight.Ceiling() return Flight.HighAlt and Flight.HIGH_MAX_HEIGHT or Flight.MAX_HEIGHT end
        function Flight.VerticalControl(state, height, velocity, input)
            local remaining = math.max(0, (state.groundHeight + Flight.Ceiling() - height) * 2.44949)
            return 9.81 + (math.min(input * 12, math.sqrt(6 * remaining)) - velocity) * 6
        end
    end
    require = function(name) check(name == "AnruisFlight/Flight", name); return Flight end
end

-- hold the climb key for two minutes; returns the highest level reached and the last one
-- pumping: release and press it again every other second; lift: how much stronger the real lift is than asked for
local function climb(ground, dt, pumping, lift)
    local state, h, v, top = { groundHeight = ground }, ground, 0, ground
    for i = 1, 120 / dt do
        local input = pumping and math.floor(i * dt) % 2 == 1 and 0 or 1
        v = v + (Flight.VerticalControl(state, h, v, input, dt) * (lift or 1) - 9.81) * dt
        h = h + v / 2.44949 * dt
        top = math.max(top, h)
    end
    return top, h
end

load()
Flight.HighAlt = true
check(climb(0, 1 / 60) > 32, "without the patch the author's mode passes level 32")

dofile(PATCH)
local patched = Flight.VerticalControl
dofile(PATCH)
check(Flight.VerticalControl == patched, "loading twice does not wrap twice")
for _, ground in ipairs({ -5, 0, 0.3, 3, 20 }) do
    for _, dt in ipairs({ 1 / 144, 1 / 60, 1 / 20, 0.0833 }) do
        local top, last = climb(ground, dt)
        local label = "ground " .. ground .. " dt " .. dt .. ": top " .. top .. " last " .. last
        check(top < 31.95, label)
        check(math.abs(last - 31) < 0.3, label .. " (should hold level 31)")
        for _, lift in ipairs({ 1, 1.2 }) do
            top = climb(ground, dt, true, lift)
            check(top < 31.95, "pumping, lift " .. lift .. ", " .. label .. ": top " .. top)
        end
    end
end
Flight.HighAlt = false
local top = climb(0, 1 / 60)
check(top > 6.8 and top < 7.3, "normal mode unchanged: " .. top)

-- another map mod version without these functions, or no mod at all
local prints, realPrint = {}, print
print = function(s) prints[#prints + 1] = s end
Flight = {}
dofile(PATCH)
check(#prints == 1 and Flight.mztCeiling == nil, "changed module is left alone and logged")
require = function() error("not found") end
dofile(PATCH)
check(#prints == 1, "silent without the mod")
print, require = realPrint, realRequire
print("anruisi_ceiling: OK (" .. (real and "real" or "model of") .. " Flight.lua)")
