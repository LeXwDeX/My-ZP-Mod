-- Half a resupply for every horde beaten at a claimed outpost.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
local function eq(got, want) if got ~= want then error("got " .. tostring(got) .. ", want " .. tostring(want), 2) end end
print, real = function() end, print
local start, minute, sent, said = nil, nil, 0, {}
isServer = function() return true end
getActivatedMods = function() return { contains = function() return true end } end
Events = { OnServerStarted = { Add = function(f) start = f end }, EveryOneMinute = { Add = function(f) minute = f end } }
ZombRand = function(n) return math.random(0, n - 1) end
local function list(t) t = t or {}; return { add = function(_, v) t[#t + 1] = v end, size = function() return #t end, get = function(_, i) return t[i + 1] end } end
ArrayList = { new = list }
local loaded, items, crate = true, {}, {}
local box = { getParent = function() return crate end, AddItem = function(_, t) items[#items + 1] = t; return { t } end, setDrawDirty = function() end }
getCell = function() return { getGridSquare = function() return loaded and {} or nil end } end
sendAddItemsToContainer = function(b, l) eq(b, box); sent = sent + l:size() end
getOnlinePlayers = function() return list({ "me", "other" }) end
sendServerCommand = function(p, m, c, a) said[#said + 1] = p; eq(m .. c, "ClaimableOutpostsSay"); eq(a.message, MZTOutpostVictory.SAID) end
local s = { claimed = true, claimedBy = "me", active = true, status = "active", threatLevel = 0, crate = { x = 1, y = 1, z = 0 }, nextRewardHour = 77 }
ModData = { getOrCreate = function(k) eq(k, "ClaimableOutposts"); return { outposts = { a = s } } end }
local extras = {}
local percent, pool = 100, { id = "ammo" }
ClaimableOutposts = {
    Config = { Outposts = { { id = "b" }, { id = "a" } }, InfestationThreat = { threatLevels = { [0] = { lootMultiplier = 1 }, [4] = { lootMultiplier = 0.6 } } } },
    DynamicHordeSpawner = { IsHordeFullyKilled = function(t) return t.hordeActive == true and t.left == 0 end, ResetHordeAttackFields = function(t) t.hordeActive, t.left = nil, nil end },
    Loot = { GetPoolForOutpost = function() return pool end, GetCycleBaseRollCount = function() return 5 end, CreateCycleContext = function() return { n = 0 } end, ClampCycleRollCount = function(_, n) return math.max(n, 4) end, RollCycleExtras = function() return extras end, RecordCycleReward = function(c) c.n = c.n + 1 end,
        PrepareRewardItem = function() error("a modded item") end, RollRewardBatch = function(_, c) return { { type = "Base.Item" .. c.n, quantity = 1 } } end },
    CrateIdentity = { Resolve = function() return crate end }, SupplyCrate = { CanReward = function() return true end, FindContainer = function() return box end },
    RewardSchedule = { AttackBlocks = function(t) return t.hordeActive == true end },
    GetLootAmountPercent = function() return percent end, IsPlayerAuthorizedForOutpost = function(_, p) return p == "me" end }
dofile(ROOT .. "/server/MZTOutpostVictory.lua"); start()
local spawner = ClaimableOutposts.DynamicHordeSpawner
local function attack(left) s.hordeActive, s.left = true, left; spawner.ResetHordeAttackFields(s); spawner.ResetHordeAttackFields(s) end -- the mod clears it twice

minute(); eq(#items, 0)
attack(3); eq(s.mztDefended, nil)                         -- gone or lost, not beaten
s.claimed = false; attack(0); eq(s.mztDefended, nil); s.claimed = true
attack(0); eq(s.mztDefended, 1); eq(s.hordeActive, nil)
loaded = false; minute(); eq(#items, 0); loaded = true     -- nobody there
s.active = false; minute(); eq(#items, 0); s.active = true -- no power
s.hordeActive = true; minute(); eq(#items, 0); s.hordeActive = nil
minute(); eq(#items == 2 or #items == 3, true); eq(sent, #items); eq(#said, 1); eq(said[1], "me"); eq(s.mztDefended, nil); eq(s.nextRewardHour, 77)
local n = #items; minute(); eq(#items, n)                  -- once
for _ = 1, 5 do attack(0) end; eq(s.mztDefended, 3)
s.claimedBy = "other"; minute(); eq(s.mztDefended, nil); eq(#items, n); s.claimedBy = "me" -- not for the next owner
local function mean() local t, kinds = 0, {}; for _ = 1, 20000 do for _, w in ipairs(MZTOutpostVictory.draw({}, s)) do t = t + 1; kinds[w.type] = (kinds[w.type] or 0) + 1 end end; return t / 20000, kinds end
local function near(x, y) eq(math.abs(x - y) < 0.03, true) end
local m, kinds = mean(); near(m, 2.5); for i = 0, 4 do near(kinds["Base.Item" .. i] / 20000, 0.5) end -- every pick of a resupply is as likely
extras = { { type = "Base.Thread", quantity = 1 } }; near((mean()), 3); extras = {}
s.threatLevel = 4; near((mean()), 2)                       -- 3 picks, but never under the mod's least number (here 4)
pool = { id = "food" }; near((mean()), 2.5)
percent = 10; near((mean()), 2); percent = 200; near((mean()), 5)
ClaimableOutposts.Loot.RollRewardBatch = nil; eq(MZTOutpostVictory.install(), false)
-- players can read it
for name, want in pairs({ ["/client/MZTOutpostsCN.lua"] = MZTOutpostVictory.SAID, ["/shared/Translate/CN/IG_UI.json"] = '"IGUI_CO_CN_DefenceReward"' }) do
    local f = io.open(ROOT .. name); eq(string.find(f:read("*a"), want, 1, true) ~= nil, true); f:close()
end
real("outpost_victory ok")
