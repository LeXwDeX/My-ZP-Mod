--[[
MZTAnruisiCeiling - keeps the helicopter of AnruisiTown (Workshop 3659676359) below map level 32.

Its high-altitude mode climbs to 40.82 levels (100 m) above the take-off point. The game has levels -32..31
only: from level 32 on FBORenderLevels.getNLevels indexes past its 32 entries, so every frame throws
ArrayIndexOutOfBoundsException (FBORenderCutaways.checkExteriorWalls) and the world is not drawn.

Flight.VerticalControl reads the limit from Flight.Ceiling(), which is relative to the take-off point and does
not know it. VerticalControl is wrapped to hand that point over; Ceiling then stops at level TOP. The normal
17 m mode is unchanged unless the helicopter starts above level 24.
]]--

if isServer() then return end

local TOP = 31 -- the last level; one level (2.4 m) is left for overshoot

local ok, Flight = pcall(require, "AnruisFlight/Flight")
if not ok or type(Flight) ~= "table" or Flight.mztCeiling then return end
if type(Flight.Ceiling) ~= "function" or type(Flight.VerticalControl) ~= "function" then
    print("[MyZombieTweaks] AnruisiTown height limit not installed: Flight has changed")
    return
end
Flight.mztCeiling = true

local ground = 0
local ceiling, control = Flight.Ceiling, Flight.VerticalControl

function Flight.Ceiling()
    return math.max(0, math.min(ceiling(), TOP - ground))
end

function Flight.VerticalControl(state, ...)
    ground = state.groundHeight or 0
    return control(state, ...)
end
