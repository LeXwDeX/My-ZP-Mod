-- More outposts for Dynamic Outposts (Workshop 3791152383), for maps it does not know.
-- To add one, add an entry to M.LIST; nothing else has to change. Fields:
--   id      never change or reuse it: the save keeps the outpost's state under it
--   map     mod id of the map it stands on; without that mod the entry is left out
--   place   its name in English; Chinese in IG_UI.json as IGUI_CO_CN_N_<place, other characters than A-Z 0-9 as _>
--   type    food, fuel, medical, ammo, industrial, mechanic, agricultural, construction, crafting or bar
--   x, y, z its centre: players claim it, and its crate stands, on this level
--   points  1 to 4 infected locations, 40 tiles away or more: { name, x, y, radius } (names are translated the same way)
--   layout  { revision, { old index, ... } } after a change of points: raise the revision; for each point its old index if it
--           stayed where it was (and keeps its infection), else 0 (starts clean)
--   radius  (12) to be cleared of zombies; days between two supplies (4); count of supplies (5)
--   yard    closed ground around it (walls, water) as { x1, y1, x2, y2 }: hordes and bosses appear outside of it only
--   gate    { x, y } just outside the yard's way in: bosses appear near it, where a way on foot leads to the centre, and the
--           attackers go there first, then to the centre
--   bridge  { x, y } the inner end of the way behind the gate: attackers go there next, then to the centre
--   roads   { { x1, y1, x2, y2 }, ... }: hordes and bosses appear on these only (20 to 85 tiles from the centre). They must
--           also be 25 to 50 tiles from a player: leave places for those at the centre and for those at the gate
-- An entry is always there and does not change the random choice of outposts. (Should that choice be made anew because the
-- world's outpost settings were changed, a claimed entry counts as one of the rural outposts.) To take one out, delete it here:
-- the mod's admin menu cannot switch it.
-- Every player and the server need the same list.
local MOD = "claimableoutposts_dynamic_hordes"
local M = {}
MZTOutpostsExtra = M

M.LIST = {
    { id = "mzt_anruisi_bunker", map = "AnruisiTown", place = "Anruisi Bunker", type = "ammo", x = 12342, y = 11656, z = 0,
        yard = { 12318, 11631, 12382, 11690 }, gate = { 12384, 11657 },     -- high fence; the river in the south; gate in the east
        bridge = { 12366, 11658 },      -- from the gate over the stream (x 12369 to 12381)
        roads = { { 12383, 11644, 12387, 11672 }, { 12388, 11654, 12424, 11659 } },     -- Spike Boulevard before the gate, the road opposite
        -- all beyond the gate in the east (user's decision, 2026-12-31): the west and north ones are gone
        points = { { "East House", 12402, 11645, 10 }, { "Northeast house", 12403, 11617, 10 },
            { "East Residence", 12459, 11658, 10 }, { "Southeast house", 12458, 11681, 10 } }, layout = { 1, { 1, 2, 0, 0 } } },
}

function M.build(e)
    local points = {}
    for i, p in ipairs(e.points) do points[i] = { name = p[1], x = p[2], y = p[3], z = 0, radius = p[4] or 10 } end
    local radius = e.radius or 12
    local layout
    if e.layout then        -- the mod's own way to carry a save's infections over to changed points, once for each revision
        layout = { revision = e.layout[1], centerChanged = false, points = {} }
        for i, old in ipairs(e.layout[2]) do layout.points[i] = { previousIndex = old, preserve = old > 0 } end
    end
    return { id = e.id, name = e.place .. " " .. string.upper(string.sub(e.type, 1, 1)) .. string.sub(e.type, 2) .. " Outpost",
        type = e.type, lootPool = e.type, center = { x = e.x, y = e.y, z = e.z or 0 }, clearRadius = radius, effectRadius = radius,
        zombieReductionPerDay = 2, rewardIntervalDays = e.days or 4, rewardCount = e.count or 5, infestationPoints = points, infestationLayout = layout,
        yard = e.yard, gate = e.gate, bridge = e.bridge, roads = e.roads, selectionPool = "rural", selectionDisabled = true }     -- never rolled; M.enable puts it in
end

function M.install()
    local mods = getActivatedMods()
    if M.ids or not mods:contains(MOD) then return end
    require "ClaimableOutposts_Config"
    require "ClaimableOutposts_AdminTools"
    local CO = ClaimableOutposts
    local all = CO and CO.Config and CO.Config.AllOutposts
    if not all or not CO.Admin or not CO.Admin.ApplyOverrides then
        print("[MyZombieTweaks] extra outposts NOT added (Dynamic Outposts changed)")
        return
    end
    M.ids = {}
    for _, e in ipairs(M.LIST) do
        if mods:contains(e.map) then
            table.insert(all, M.build(e))
            table.insert(M.ids, e.id)
        end
    end
    -- the last step of the world's choice of outposts
    local apply = CO.Admin.ApplyOverrides
    CO.Admin.ApplyOverrides = function(data)
        local ids, has = {}, {}
        for _, id in ipairs(data.enabledOutposts or {}) do
            table.insert(ids, id)
            has[tostring(id)] = true
        end
        for _, id in ipairs(M.ids) do
            if not has[id] then table.insert(ids, id) end
        end
        data.enabledOutposts = ids
        return apply(data)
    end
    print("[MyZombieTweaks] extra outposts: " .. #M.ids)
end
M.install()
