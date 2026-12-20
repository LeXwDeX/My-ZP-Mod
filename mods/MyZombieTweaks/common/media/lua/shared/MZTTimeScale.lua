--[[
MZTTimeScale - the one time-scale factor of MyZombieTweaks.

The server runs a short day (DayLength 30 min); survival timers and consumables
are slowed by SLOW so they keep the pace of the game clock. Every scaled thing
uses FACTOR (= 1 / SLOW) and applies it inside its own function:

  shared/TimeScaleGlobals.lua   hunger / thirst base increments (ZomboidGlobals)
  server/TimeScaleFire.lua      campfire / BBQ / fireplace fuel per game minute
  server/TimeScaleWaterPumpFix.lua  WaterPipes pump filter / efficiency loss
  client/TimeScaleStats.lua     Food Healing timer drain per update

Outside Lua the same SLOW is applied by the server agents; tools/verify_checks.py
(check "timescale") asserts they agree:
  server/manifest.json  tsc.nutritionScale / tsc.calorieScale = 1 / SLOW
  patches/food-rot      Food rot constant = 0.4 / SLOW  (0.4 = FoodRotSpeed 5)

Every consumer is already per game time (per game minute, per game second or per
update * GameTime multiplier), so the factor does not depend on the game speed.
]]

MZTTimeScale = MZTTimeScale or {}
MZTTimeScale.SLOW = 5
MZTTimeScale.FACTOR = 1 / MZTTimeScale.SLOW

return MZTTimeScale
