-- Regression: the client food-healing correction runs on every update, so the timer never saw-tooths,
-- and a stale baseline after an unscaled period does not push the timer back up.
local origNext = _G.next
_G.next = nil
local function eq(a, b, m) if math.abs(a - b) > 1e-6 then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end
local function ok(c, m) if not c then error("ASSERTION FAILED: " .. m) end end

local handlers, server = {}, nil
Events = { OnServerCommand = { Add = function(f) server = f end }, OnGameStart = { Add = function() end },
    OnPlayerUpdate = { Add = function(f) handlers.update = f end }, OnPlayerDeath = { Add = function() end } }
local timer, minutes, mult = 1000, 30, 1
local bd = { getHealthFromFoodTimer = function() return timer end, setHealthFromFoodTimer = function(_, v) timer = v end }
local player = { getBodyDamage = function() return bd end, getUsername = function() return "me" end }
function getPlayer() return player end
function getGameTime() return { getMinutesPerDay = function() return minutes end, getMultiplier = function() return mult end } end
function sendClientCommand() end
function getTimestampMs() return 0 end -- constant: a time throttle would never run the handler again
os.time = os.time
dofile("mods/MyZombieTweaks/common/media/lua/client/TimeScaleStats.lua")
server("MyZombieTweaks", "setParams", { referenceMinutes = 180, globalScale = 1.0, debugLog = false })

local function tick(drain) timer = timer - drain; handlers.update(player) end
handlers.update(player)
local prev = timer
for i = 1, 60 do
    tick(1)
    ok(timer <= prev + 1e-9, "timer never rises while draining (tick " .. i .. ")")
    eq(prev - timer, 1 / 6, "every tick drains exactly factor x vanilla (tick " .. i .. ")")
    prev = timer
end
-- eating refills: kept in full
timer = timer + 500; handlers.update(player); prev = timer
tick(1); eq(prev - timer, 1 / 6, "drain after a refill still scaled")
-- unscaled period (factor 1), then back to scaled: no jump upwards
minutes = 180; prev = timer
for i = 1, 20 do tick(1) end
eq(prev - timer, 20, "unscaled period drains at vanilla speed")
minutes = 30; prev = timer
tick(1)
eq(prev - timer, 1 / 6, "first scaled tick after an unscaled period is not pushed up")
_G.next = origNext
print("time_scale_food_healing OK")
