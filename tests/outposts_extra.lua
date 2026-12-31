-- Our own outposts for Dynamic Outposts, and the bosses that come with its hordes.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
local function eq(got, want) if got ~= want then error("got " .. tostring(got) .. ", want " .. tostring(want), 2) end end
local function quiet(f) local p = print; print = function() end; local ok, e = pcall(f); print = p; if not ok then error(e, 2) end end
require = function() end
local mods = { claimableoutposts_dynamic_hordes = true, AnruisiTown = true, ResidentEvilBOWs = true }
getActivatedMods = function() return { contains = function(_, id) return mods[id] == true end } end
local seen
local function load()
    ClaimableOutposts = { Config = { AllOutposts = { { id = "old" } } }, Admin = { ApplyOverrides = function(d) seen = d.enabledOutposts; return seen end } }
    quiet(function() dofile(ROOT .. "/shared/MZTOutpostsExtra.lua") end)
end
load()
local all, M = ClaimableOutposts.Config.AllOutposts, MZTOutpostsExtra
eq(#all, 1 + #M.LIST); eq(all[2].name, "Anruisi Bunker Ammo Outpost"); eq(all[2].center.x, 12342); eq(all[2].selectionDisabled, true)
eq(all[2].selectionPool, "rural")
ClaimableOutposts.Admin.ApplyOverrides({ enabledOutposts = { "old" } }); eq(#seen, 1 + #M.LIST); eq(seen[2], "mzt_anruisi_bunker")
ClaimableOutposts.Admin.ApplyOverrides({ enabledOutposts = seen }); eq(#seen, 1 + #M.LIST)      -- not twice
ClaimableOutposts.Admin.ApplyOverrides({}); eq(#seen, #M.LIST)
-- every entry is usable
local TYPES = " food fuel medical ammo industrial mechanic agricultural construction crafting bar "
local ids = {}
local f = io.open(ROOT .. "/shared/Translate/CN/IG_UI.json"); local cn = f:read("*a"); f:close()
local function named(n) return string.find(cn, '"IGUI_CO_CN_N_' .. string.gsub(n, "[^A-Za-z0-9]+", "_") .. '"', 1, true) ~= nil end
for _, e in ipairs(M.LIST) do
    eq(ids[e.id], nil); ids[e.id] = true
    eq(string.find(TYPES, " " .. e.type .. " ", 1, true) ~= nil, true); eq(named(e.place), true)
    eq(#e.points >= 1 and #e.points <= 4, true)
    for _, p in ipairs(e.points) do
        eq(named(p[1]), true); eq((p[2] - e.x) ^ 2 + (p[3] - e.y) ^ 2 >= 1600, true)
    end
end
-- the bunker: every infected location beyond its gate in the east; a save's infections in the west and north end, once
local bunker = all[2]
for _, p in ipairs(bunker.infestationPoints) do eq(p.x > bunker.gate[1], true) end
eq(#bunker.infestationLayout.points, #bunker.infestationPoints)
local DO = os.getenv("DYNAMIC_OUTPOSTS_LUA")       -- the mod's own migration, when it is at hand
if DO then
    dofile(DO .. "/shared/ClaimableOutposts_LocationMigration.lua")
    local st = { infestations = { [1] = true, ["1"] = true, [2] = false, [3] = true, ["3"] = true, [4] = true, ["4"] = true }, infestationSpawned = { [1] = true, [3] = true }, threatLevel = 3, crate = "c", active = true }
    eq(ClaimableOutposts.ApplyLocationLayoutMigration(bunker, st), true)
    eq(st.infestations[1], true); eq(st.infestationSpawned[1], true); eq(st.infestations[2], false); eq(st.infestations[3], false); eq(st.infestations["4"], false)
    eq(st.threatLevel, 1); eq(st.crate, "c"); eq(st.active, true)
    st.infestations[3] = true; eq(ClaimableOutposts.ApplyLocationLayoutMigration(bunker, st), false); eq(st.infestations[3], true)
else
    print("skipped: the save's conversion (set DYNAMIC_OUTPOSTS_LUA)")
end
mods.AnruisiTown = false; load(); eq(#ClaimableOutposts.Config.AllOutposts, 1)      -- no map, no outpost

-- bosses
local rolls, sent, start = {}, {}, nil
isServer = function() return true end
ZombRand = function(n) if #rolls > 0 then return table.remove(rolls, 1) end return math.random(0, n - 1) end
Events = { OnServerStarted = { Add = function(fn) start = fn end } }
triggerEvent = function(_, m, c, _, a) sent[#sent + 1] = a; eq(m, "REBows"); eq(c, "new"); eq(a.n, nil) end
local free, open, near, safe, way = true, true, false, nil, {}
SafeHouse = { getSafeHouse = function() return safe end }
getCell = function() return { getGridSquare = function() return { isFree = function() return free end, isOutside = function() return true end, getRoom = function() end } end } end
ClaimableOutposts.Mutants = { SpawnHordeSpecials = function() return 2, 4 end }
ClaimableOutposts.DynamicHordeSpawner = { ResolveSatelliteHordeAnchor = function(o, p) return p and { x = 1, y = 1, z = 0 } end }
local went
ClaimableOutposts.HordeNavigation = { Route = function(_, c) went = c; return 'issued' end, Wake = function(_, _, c) went = c; return true end }
ClaimableOutposts.SpawnSafety = { IsPlayerNearHordeSpawn = function() return true end, SnapshotPlayers = function() return {} end, IsWithinOutpostHordeRing = function() return true end, IsHordePlayerClear = function(x) return not near or x >= 135 end }
ClaimableOutposts.HordeReachability = { HasOpenEscape = function() return open end, Build = function() return way end, Contains = function(g, x) return g ~= nil and x <= 12390 end }
dofile(ROOT .. "/server/MZTOutpostBosses.lua"); quiet(start)
local B = MZTOutpostBosses
rolls = { 0, 0, 50 }; eq(#B.pick(), 1)
rolls = { 0, 0, 49, 0, 20 }; eq(#B.pick(), 2)
rolls = { 99, 0, 49, 0, 19, 0 }; eq(#B.pick(), 3)
local count = { 0, 0, 0 }
for _ = 1, 20000 do
    local got, dup = B.pick(), {}
    for _, t in ipairs(got) do eq(dup[t], nil); dup[t] = true end
    count[#got] = count[#got] + 1
end
eq(math.abs(count[1] / 20000 - 0.5) < 0.02 and math.abs(count[3] / 20000 - 0.1) < 0.02, true)
local post = { id = "a", center = { x = 100, y = 100, z = 0 } }
local args = { player = "p", origins = { { spawnX = 140, spawnY = 100, spawnZ = 0 } } }
local a, b
quiet(function() a, b = ClaimableOutposts.Mutants.SpawnHordeSpecials(post, {}, args) end)
eq(a, 2); eq(b, 4); eq(#sent >= 1 and #sent <= 3, true)         -- the horde's own count is not touched
for _, s in ipairs(sent) do local d = math.sqrt((s.x - 100) ^ 2 + (s.y - 100) ^ 2); eq(d > 18 and d < 31 and s.x > 100, true) end
local function attack() sent = {}; quiet(function() ClaimableOutposts.Mutants.SpawnHordeSpecials(post, {}, args) end); return #sent end
near = true; eq(attack() >= 1, true); for _, s in ipairs(sent) do eq(s.x >= 135, true) end      -- players in the way: beside the horde
near, open = false, false; eq(attack(), 0)      -- a walled yard
open, safe = true, {}; eq(attack(), 0)          -- a safehouse
safe, sent, free = nil, {}, false
quiet(function() ClaimableOutposts.Mutants.SpawnHordeSpecials(post, {}, args) end); eq(#sent, 0)
quiet(function() a = ClaimableOutposts.Mutants.SpawnHordeSpecials(post, {}, { origins = {} }) end); eq(a, 2)
-- a walled place: outside its yard only, by the gate, with a way in
mods.AnruisiTown = true
local mutants, safety, reach = ClaimableOutposts.Mutants, ClaimableOutposts.SpawnSafety, ClaimableOutposts.HordeReachability
local spawner, nav = ClaimableOutposts.DynamicHordeSpawner, ClaimableOutposts.HordeNavigation
load(); ClaimableOutposts.Mutants, ClaimableOutposts.SpawnSafety, ClaimableOutposts.HordeReachability = mutants, safety, reach
post, free, open, near = ClaimableOutposts.Config.AllOutposts[2], true, true, false
args.origins = { { spawnX = 12385, spawnY = 11630, spawnZ = 0 } }
for _ = 1, 50 do
    eq(attack() >= 1, true)
    for _, s in ipairs(sent) do eq((s.x > 12383 and s.x < 12388 and s.y > 11644 and s.y < 11671) or (s.x > 12388 and s.x < 12391 and s.y > 11654 and s.y < 11660), true) end
end
way = nil; eq(attack(), 0)
eq(safety.IsWithinOutpostHordeRing(12350, 11640, 12342, 11656), false); eq(safety.IsWithinOutpostHordeRing(12350, 11628, 12342, 11656), false)
eq(safety.IsWithinOutpostHordeRing(12385, 11650, 12342, 11656), true); eq(safety.IsWithinOutpostHordeRing(12420, 11656, 12342, 11656), true)
for x = 12250, 12440 do for y = 11560, 11750 do     -- in the east only, before the gate
    if safety.IsWithinOutpostHordeRing(x, y, 12342, 11656) then eq(x > 12382 and y >= 11644 and y <= 11672, true) end
end end
-- there is a place for those who defend from the centre, from the bridge and from the gate
for _, px in ipairs({ 12342, 12370, 12382 }) do
    local n = 0
    for x = 12383, 12424 do for y = 11644, 11672 do
        local d = (x - px) ^ 2 + (y - 11657) ^ 2
        if d >= 625 and d <= 2500 and safety.IsWithinOutpostHordeRing(x, y, 12342, 11656) then n = n + 1 end
    end end
    eq(n >= 60, true)
end
for _ = 1, 200 do       -- the group's middle: on a road, away from the players
    near = true; local clear = safety.IsHordePlayerClear; safety.IsHordePlayerClear = function(_, y) return y <= 11650 end
    local p = spawner.ResolveSatelliteHordeAnchor(post, {}); safety.IsHordePlayerClear = clear
    eq(p.x >= 12383 and p.x <= 12387 and p.y >= 11644 and p.y <= 11650, true)
end
eq(spawner.ResolveSatelliteHordeAnchor(post, nil), nil); eq(spawner.ResolveSatelliteHordeAnchor({ center = post.center }, {}).x, 1)
-- through the gate, over the bridge, then to the centre
local function goes(x, y, c) nav.Route({ getX = function() return x end, getY = function() return y end }, c or post.center, "i"); return went.x, went.y end
local gx, gy = goes(12385.5, 11630.5); eq(gx, 12384); eq(gy, 11657)
eq(goes(12384.5, 11657.5), 12366); eq(goes(12380.5, 11657.5), 12366); eq(goes(12340.5, 11623.5), 12384)
eq(goes(12370.5, 11657.5), 12342); eq(goes(12350.5, 11640.5), 12342)
nav.Wake({ getX = function() return 12400 end, getY = function() return 11657 end }, "i", post.center); eq(went.x, 12384)
eq(goes(5, 5, { x = 9, y = 9 }), 9)
for _, p in ipairs({ { 12385, 11644 }, { 12385, 11672 }, { 12424, 11656 } }) do      -- a whole walk: each stop once, none reached (the mod ends the way there)
    local x, y, stops, last = p[1] + 0.5, p[2] + 0.5, {}, nil
    for _ = 1, 500 do
        local tx, ty = goes(x, y)
        local d = math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2)
        if tx ~= last then stops[#stops + 1] = tx; last = tx end
        if d <= 2.6 then break end
        x, y = x + (tx - x) / d * 0.5, y + (ty - y) / d * 0.5
    end
    eq(table.concat(stops, " "), "12384 12366 12342"); eq(math.abs(x - 12342) < 3, true)
end
eq(safety.IsWithinOutpostHordeRing(12350, 11640, 1, 1), true)        -- another outpost
print("outposts_extra ok")
