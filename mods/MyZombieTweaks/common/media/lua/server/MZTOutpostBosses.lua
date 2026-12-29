-- Dynamic Outposts (3791152383) + Resident Evil BOWs (3860548217): every horde that attacks a claimed outpost brings
-- 1 to 3 different bosses: the first always, the second at 50 %, the third, after a second, at 20 %.
-- They are asked for the way the creatures' own mod makes one for a player (command "new", without "n": no cooldown and
-- not subject to its switches for bosses that come by themselves). They are no zombies, so the horde's count, and with it
-- the end of the attack, leaves them out. G comes in his last stage only: the first two would change into the next.
if not isServer() then return end

local M = {}
MZTOutpostBosses = M
M.BOSSES = { "retyrant", "remrx", "renemesis", "relisa", "reblacktiger", "reg3" }
M.CHANCES = { 100, 50, 20 }
M.NEAR, M.FAR = 20, 28        -- tiles from the outpost's centre

function M.pick()
    local pool, out = {}, {}
    for i, t in ipairs(M.BOSSES) do pool[i] = t end
    for _, chance in ipairs(M.CHANCES) do
        if ZombRand(100) >= chance then break end
        table.insert(out, table.remove(pool, ZombRand(#pool) + 1))
    end
    return out
end

-- The horde's own rules for a place: no player near, no safehouse, outdoors, and open ground around it (never a walled yard).
local function good(sq, x, y, players)
    return sq and sq:isFree(false) and sq:isOutside() and not sq:getRoom() and not SafeHouse.getSafeHouse(sq)
        and ClaimableOutposts.SpawnSafety.IsHordePlayerClear(x, y, players)
        and ClaimableOutposts.HordeReachability.HasOpenEscape(x, y, 0)
end

local function inside(yard, x, y) return x >= yard[1] and x <= yard[3] and y >= yard[2] and y <= yard[4] end

local function onRoad(roads, x, y)
    for _, r in ipairs(roads) do if inside(r, x, y) then return true end end
    return false
end

-- our outpost with this centre
local function ours(cx, cy)
    for _, o in ipairs(ClaimableOutposts.Config.AllOutposts or {}) do
        if (o.yard or o.roads) and o.center.x == cx and o.center.y == cy then return o end
    end
end

-- Where an attacker at x, y goes next: outside of the yard to its gate, from there over the bridge, then to the centre.
function M.goal(o, center, x, y)
    if not o or not o.yard or not o.gate then return center end
    local g, b = o.gate, o.bridge
    local toGate = (x - g[1]) ^ 2 + (y - g[2]) ^ 2
    if not inside(o.yard, math.floor(x), math.floor(y)) and toGate > 16 then return { x = g[1], y = g[2], z = 0 } end
    if b and toGate < (x - b[1]) ^ 2 + (y - b[2]) ^ 2 then return { x = b[1], y = b[2], z = 0 } end
    return center
end

-- An outpost with a yard or roads (MZTOutpostsExtra): its hordes appear outside of the yard, on the roads. All of the mod's
-- choices of a place for an attacker go through this one check, which knows the outpost by its centre.
function M.guardYards()
    local safety = ClaimableOutposts.SpawnSafety
    local ring = safety.IsWithinOutpostHordeRing
    safety.IsWithinOutpostHordeRing = function(x, y, cx, cy)
        local o = ours(cx, cy)
        if not o then return ring(x, y, cx, cy) end
        local fx, fy = math.floor(x), math.floor(y)
        if o.yard and inside(o.yard, fx, fy) then return false end
        if not o.roads then return ring(x, y, cx, cy) end
        local d = (x - cx) ^ 2 + (y - cy) ^ 2
        return onRoad(o.roads, fx, fy) and d >= 20 * 20 and d <= 85 * 85
    end
    -- the middle of the group: a place on the roads which that check and the distance from the players allow
    local spawner = ClaimableOutposts.DynamicHordeSpawner
    local anchor = spawner.ResolveSatelliteHordeAnchor
    spawner.ResolveSatelliteHordeAnchor = function(outpost, point)
        local a = anchor(outpost, point)
        if not a or not outpost.roads then return a end
        local players = safety.SnapshotPlayers() or {}
        for try = 1, 60 do
            local r = outpost.roads[ZombRand(#outpost.roads) + 1]
            local x, y = r[1] + ZombRand(r[3] - r[1] + 1), r[2] + ZombRand(r[4] - r[2] + 1)
            if try == 1 or (safety.IsWithinOutpostHordeRing(x, y, outpost.center.x, outpost.center.y)
                and safety.IsPlayerNearHordeSpawn(x, y, players) and safety.IsHordePlayerClear(x, y, players)) then
                a.x, a.y, a.projected = x, y, true
                if try > 1 then break end
            end
        end
        return a
    end
    -- the way in, for each step and for an attacker that was unloaded and comes back
    local nav = ClaimableOutposts.HordeNavigation
    local route, wake = nav.Route, nav.Wake
    local function nextStop(zombie, center)
        local o = zombie and center and ours(tonumber(center.x), tonumber(center.y))
        return o and M.goal(o, center, zombie:getX(), zombie:getY()) or center
    end
    nav.Route = function(zombie, center, instance) return route(zombie, nextStop(zombie, center), instance) end
    if wake then nav.Wake = function(zombie, instance, center) return wake(zombie, instance, nextStop(zombie, center)) end end
end

-- first on the horde's side, as near as those rules allow so that it notices who defends the outpost; else beside the horde.
-- With a yard: outside, by its gate (and on its roads), else beside the horde, and only where a way on foot leads to the centre ("graph").
function M.spot(outpost, origin, used, graph)
    local center, gate, reach = outpost.center, outpost.gate, ClaimableOutposts.HordeReachability
    local cell, players = getCell(), ClaimableOutposts.SpawnSafety.SnapshotPlayers()
    if not players then return end
    local toward = math.atan2(origin.spawnY - center.y, origin.spawnX - center.x)
    for try = 1, 80 do
        local x, y
        if try <= 40 and gate then
            x, y = gate[1] + ZombRand(17) - 8, gate[2] + ZombRand(25) - 12
        elseif try <= 40 then
            local a, d = toward + (ZombRand(200) - 100) / 100 * 0.6, M.NEAR + ZombRand(M.FAR - M.NEAR + 1)
            x, y = math.floor(center.x + math.cos(a) * d), math.floor(center.y + math.sin(a) * d)
        else
            x, y = math.floor(origin.spawnX) + ZombRand(9) - 4, math.floor(origin.spawnY) + ZombRand(9) - 4
        end
        if not used[x .. "," .. y] and not (outpost.yard and (inside(outpost.yard, x, y) or not reach.Contains(graph, x, y, 0))) and (not outpost.roads or onRoad(outpost.roads, x, y))
            and good(cell:getGridSquare(x, y, 0), x, y, players) then
            used[x .. "," .. y] = true
            return x, y
        end
    end
end

function M.spawn(outpost, args)
    local origin, player = args.origins and args.origins[1], args.player
    if not origin or not origin.spawnX or not origin.spawnY or not player then return 0 end
    local n, used = 0, {}
    local graph = outpost.yard and ClaimableOutposts.HordeReachability.Build(outpost.center.x, outpost.center.y, outpost.center.z)
    for _, kind in ipairs(M.pick()) do
        local x, y = M.spot(outpost, origin, used, graph)
        if x then
            triggerEvent("OnClientCommand", "REBows", "new", player, { t = kind, x = x + 0.5, y = y + 0.5, z = 0 })
            n = n + 1
        end
    end
    print("[MyZombieTweaks] outpost horde at " .. tostring(outpost.id) .. ": bosses " .. n)
    return n
end

function M.install()
    local mutants = ClaimableOutposts and ClaimableOutposts.Mutants
    if not mutants or type(mutants.SpawnHordeSpecials) ~= "function" then return false end
    -- called once for every attack whose zombies did appear
    local original = mutants.SpawnHordeSpecials
    mutants.SpawnHordeSpecials = function(outpost, state, args)
        local spawned, wanted = original(outpost, state, args)
        local ok, err = pcall(M.spawn, outpost, args or {})
        if not ok then print("[MyZombieTweaks] outpost bosses: " .. tostring(err)) end
        return spawned, wanted
    end
    M.guardYards()
    return true
end

Events.OnServerStarted.Add(function()
    local mods = getActivatedMods()
    if not mods:contains("claimableoutposts_dynamic_hordes") or not mods:contains("ResidentEvilBOWs") then return end
    print("[MyZombieTweaks] outpost bosses " .. (M.install() and "on" or "NOT applied (Dynamic Outposts changed)"))
end)
