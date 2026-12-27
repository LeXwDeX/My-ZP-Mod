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
M.FAR, M.NEAR, M.PLAYER = 26, 16, 14        -- tiles from the outpost's centre, and at least this far from a player

function M.pick()
    local pool, out = {}, {}
    for i, t in ipairs(M.BOSSES) do pool[i] = t end
    for _, chance in ipairs(M.CHANCES) do
        if ZombRand(100) >= chance then break end
        table.insert(out, table.remove(pool, ZombRand(#pool) + 1))
    end
    return out
end

local function clearOfPlayers(x, y)
    local list = getOnlinePlayers()
    for i = 0, list:size() - 1 do
        local p = list:get(i)
        local dx, dy = p:getX() - x, p:getY() - y
        if dx * dx + dy * dy < M.PLAYER * M.PLAYER then return false end
    end
    return true
end

-- on the horde's side of the outpost and near enough to notice who defends it; if nothing is free there, any side
function M.spot(center, origin, used)
    local cell = getCell()
    local toward = math.atan2(origin.spawnY - center.y, origin.spawnX - center.x)
    for try = 1, 80 do
        local a = toward + (ZombRand(200) - 100) / 100 * (try <= 40 and 0.6 or math.pi)
        local d = M.NEAR + ZombRand(M.FAR - M.NEAR + 1)
        local x, y = math.floor(center.x + math.cos(a) * d), math.floor(center.y + math.sin(a) * d)
        local sq = cell:getGridSquare(x, y, 0)
        if sq and not used[x .. "," .. y] and sq:isFree(false) and not sq:getRoom() and clearOfPlayers(x, y) then
            used[x .. "," .. y] = true
            return x, y
        end
    end
end

function M.spawn(outpost, args)
    local origin, player = args.origins and args.origins[1], args.player
    if not origin or not origin.spawnX or not origin.spawnY or not player then return 0 end
    local n, used = 0, {}
    for _, kind in ipairs(M.pick()) do
        local x, y = M.spot(outpost.center, origin, used)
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
    return true
end

Events.OnServerStarted.Add(function()
    local mods = getActivatedMods()
    if not mods:contains("claimableoutposts_dynamic_hordes") or not mods:contains("ResidentEvilBOWs") then return end
    print("[MyZombieTweaks] outpost bosses " .. (M.install() and "on" or "NOT applied (Dynamic Outposts changed)"))
end)
