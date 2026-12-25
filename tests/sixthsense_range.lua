-- Sixth Sense range halved: 16 -> 8 squares, including the corners of the scanned area.
local realPrint = print
print = function() end
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected " .. tostring(b) .. " got " .. tostring(a)) end end
local onStart
isServer = function() return false end
Events = { OnGameStart = { Add = function(f) onStart = f end } }
dofile("mods/MyZombieTweaks/common/media/lua/client/MZTSixthSenseRange.lua")

SixthSense = nil
onStart() -- without Sixth Sense: no error
eq(SixthSense, nil, "absent")

local nearest
SixthSense = { maxCheckSquare = 17, getSixthSenseDistance = function() return nearest end }
onStart(); onStart()
eq(SixthSense.maxCheckSquare, 8, "scan range")
for _, case in ipairs({ { 0.5, 0.5 }, { 7.9, 7.9 }, { 8, 1000 }, { 11.3, 1000 }, { 15.9, 1000 }, { 1000, 1000 } }) do
    nearest = case[1]
    eq(SixthSense.getSixthSenseDistance({}), case[2], "distance " .. case[1])
end
print = realPrint
