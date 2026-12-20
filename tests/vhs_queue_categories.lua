-- Regression: VHSQueue plays tapes by category (entertainment / every trained skill / recipes) and can hold a
-- skill tape back while the player has no skill book XP bonus for it; resuming plays the held tape anyway.
_G.next = nil
local function eq(a, b, m) if a ~= b then error("ASSERTION FAILED: " .. m .. " expected=" .. tostring(b) .. " actual=" .. tostring(a)) end end
local function ok(c, m) if not c then error("ASSERTION FAILED: " .. m) end end

local ROOT = "mods/MyZombieTweaks/common/media/lua/"
print = function() end

-- ---- tape mocks (RecordedMedia lines are zero-based, like the Java binding)
local nextId = 100
local function tape(codeLines, idOverride)
    nextId = nextId + 1
    local id = idOverride or nextId
    local media = {
        getLineCount = function() return #codeLines end,
        getLine = function(_, i) local c = codeLines[i + 1]; return c and { getCodes = function() return c end } or nil end,
    }
    local item
    item = {
        getID = function() return id end,
        getName = function() return "Tape" .. id end,
        getRecordedMediaIndex = function() return id end,
        getMediaData = function() return media end,
    }
    return item
end

dofile(ROOT .. "shared/VHSQueueShared.lua")
local S = VHSQueueShared

local relax = tape({ "BOR-10,STS-5" })
local electric = tape({ "ELC+10", "MEC+5,ELC+3" })
local carpenter = tape({ "CRP+20" })
local recipe = tape({ "RCP=Make Thing" })
local mixed = tape({ "BOR-10,XXX+1" })
local empty = tape({})
local sprint = tape({ "SPR+5,SNE+5" })

local function skills(item) return table.concat(S.mediaInfo(item).skills, ",") end
eq(S.mediaInfo(relax).kind, "relax", "BOR/STS tape is entertainment")
eq(S.mediaInfo(electric).kind, "learn", "skill tape is learn")
eq(skills(electric), "ELC,MEC", "a tape belongs to every skill it trains, deduplicated")
eq(skills(carpenter), "CRP", "carpentry code")
eq(S.mediaInfo(recipe).kind, "learn", "recipe tape is learn")
ok(S.mediaInfo(recipe).recipe and #S.mediaInfo(recipe).skills == 0, "recipe flagged, no skill")
eq(S.mediaInfo(mixed).kind, "other", "unknown effect keeps it out of entertainment")
eq(S.mediaInfo(empty).kind, "other", "empty tape is other")
eq(skills(sprint), "SPR,SNE", "movement skills known")
ok(S.mediaInfo(electric) == S.mediaInfo(electric), "classification is cached per tape")

-- ---- categories
ok(S.validCategory("all") and S.validCategory("learn") and S.validCategory("relax") and S.validCategory("recipe"), "base categories valid")
ok(S.validCategory("skill:ELC") and not S.validCategory("skill:ZZZ") and not S.validCategory("bogus") and not S.validCategory(nil), "skill category validated")
ok(S.matchesCategory(electric, "all") and S.matchesCategory(relax, "all") and S.matchesCategory(mixed, "all"), "all matches everything")
ok(S.matchesCategory(relax, "relax") and not S.matchesCategory(electric, "relax"), "relax tab")
ok(S.matchesCategory(electric, "learn") and S.matchesCategory(recipe, "learn") and not S.matchesCategory(relax, "learn"), "all-skills tab")
ok(S.matchesCategory(electric, "skill:ELC") and S.matchesCategory(electric, "skill:MEC") and not S.matchesCategory(electric, "skill:CRP"), "multi-skill tape in each skill tab")
ok(S.matchesCategory(recipe, "recipe") and not S.matchesCategory(electric, "recipe"), "recipe tab")
eq(S.categorySkill("skill:ELC"), "ELC", "categorySkill")
eq(S.categorySkill("all"), nil, "categorySkill nil for others")

-- ---- labels never expose a key
_G.getText = function(key) return key end
eq(S.categoryLabel("all"), "All", "fallback label when translation missing")
eq(S.categoryLabel("skill:ELC"), "Electricity", "skill label falls back to the English name")
_G.getText = function(key) if key == "IGUI_perks_Electricity" then return "电工" end return key end
eq(S.categoryLabel("skill:ELC"), "电工", "skill label uses the vanilla perk name")
eq(S.categoryLabel("skill:CRP"), "Carpentry", "unknown translation never shows a raw key")

-- ---- book bonus
local mult = {}
local function player(m)
    return { getXp = function() return { getMultiplier = function(_, perk) return m[perk] or 0 end } end }
end
Perks = { Electricity = "perk.elc", Mechanics = "perk.mec", Woodwork = "perk.crp" }
local p = player({ ["perk.elc"] = 1.25 })
ok(S.skillHasBonus(p, "ELC"), "bonus when multiplier > 0")
ok(not S.skillHasBonus(p, "MEC"), "no bonus without multiplier")
ok(not S.skillHasBonus(p, "NIM"), "missing perk is no bonus, not an error")
eq(table.concat(S.bonusCodes(p), ","), "ELC", "bonusCodes lists skills with a bonus")
ok(S.bonusSet({ "ELC", "evil", 5 }).ELC and not S.bonusSet({ "evil" }).evil, "bonus lists from the network are filtered")

local info = S.mediaInfo(electric)
ok(S.lacksBonus(info, "all", {}), "no bonus for any trained skill")
ok(not S.lacksBonus(info, "all", { MEC = true }), "one bonus is enough in the all view")
ok(S.lacksBonus(info, "skill:ELC", { MEC = true }), "only the played skill counts in a skill tab")
ok(not S.lacksBonus(info, "skill:ELC", { ELC = true }), "bonus for the played skill")
ok(not S.lacksBonus(S.mediaInfo(relax), "all", {}), "entertainment never needs a bonus")
ok(not S.lacksBonus(S.mediaInfo(recipe), "all", {}), "recipe tape never needs a bonus")

-- ---- server: hold / resume
local clock = 0
function getTimestampMs() return clock end
local clientHandlers, tickFns, sent = {}, {}, {}
Events = {
    OnClientCommand = { Add = function(f) clientHandlers[#clientHandlers + 1] = f end },
    OnTick = { Add = function(f) tickFns[#tickFns + 1] = f end, Remove = function(f) for i = #tickFns, 1, -1 do if tickFns[i] == f then table.remove(tickFns, i) end end end },
}
function sendServerCommand(pl, module, command, args) sent[#sent + 1] = { command = command, args = args, player = pl } end

local function square(x, y) return { getX = function() return x end, getY = function() return y end, getZ = function() return 0 end } end
local container = { items = {} }
function container:Remove(item) for i, v in ipairs(self.items) do if v == item then table.remove(self.items, i); item.box = nil; return end end end
function container:contains(item) for _, v in ipairs(self.items) do if v == item then return true end end return false end
function container:AddItem(item) self.items[#self.items + 1] = item; item.box = self; return item end
local function store(item) container:AddItem(item); item.getContainer = function(self) return self.box end; return item end

local vcr = { media = nil, playing = false }
function vcr:getIsTurnedOn() return true end
function vcr:hasMedia() return self.media ~= nil end
function vcr:addMediaItem(item) self.media = item end
function vcr:removeMediaItem(box) if self.media then box:AddItem(self.media); self.media = nil end end
function vcr:StartPlayMedia() self.playing = true end
function vcr:StopPlayMedia() self.playing = false end
function vcr:isPlayingMedia() return self.playing end

local tvData = { vhsQueueInstalled = true }
local tv = { getSquare = function() return square(10, 10) end, getModData = function() return tvData end, getDeviceData = function() return vcr end }
local pc = { getSquare = function() return square(11, 10) end }
local storage = { getSquare = function() return square(10, 10) end }
local owner = { getSquare = function() return square(10, 11) end, getOnlineID = function() return 7 end }
local bonusMap = {}
owner.getXp = function() return { getMultiplier = function(_, perk) return bonusMap[perk] or 0 end } end

S.findObjectAt = function() return tv end
S.isPremiumTelevision = function() return true end
S.linkedStorage = function() return storage end
S.linkedComputer = function() return pc end
S.containerOf = function(o) if o == storage then return container end return nil end
S.inventoryItems = function(c) local out = {}; for _, v in ipairs(c.items) do out[#out + 1] = v end; return out end
S.isVHS = function() return true end
S.mediaItemId = function(item) return item:getID() end
S.playerFinishedVHS = function() return false end
dofile(ROOT .. "server/VHSQueueServer.lua")

local function command(name, args)
    args.tvX, args.tvY, args.tvZ = 10, 10, 0
    for _, f in ipairs(clientHandlers) do f("VHSQueue", name, owner, args) end
end
local function tick(times)
    for _ = 1, times or 1 do
        clock = clock + 1000
        for _ = 1, 10 do for _, f in ipairs({ unpack(tickFns) }) do f() end end
    end
end
local function lastState()
    for i = #sent, 1, -1 do if sent[i].command == "batchState" then return sent[i].args end end
end
local function reset()
    container.items = {}
    vcr.media, vcr.playing = nil, false
    command("stopBatch", {})
    sent = {}
end

-- no autoPause: skill tape inserted and played
local t1 = store(tape({ "ELC+10" }))
command("startBatch", { category = "all" })
tick(3)
ok(vcr.media == t1 and vcr.playing, "without autoPause a skill tape plays regardless of bonus")
reset()

-- autoPause + no bonus: held before it is even inserted
t1 = store(tape({ "ELC+10" }))
command("startBatch", { category = "all", autoPause = true })
tick(3)
ok(vcr.media == nil, "tape not inserted while there is no book bonus")
ok(container:contains(t1), "tape stays in storage")
local st = lastState()
ok(st and st.phase == "paused" and st.paused == true and st.pauseReason == "noBonus" and st.autoPause == true, "client told the batch is held for a missing bonus")
tick(3)
ok(vcr.media == nil, "still held on later ticks")

-- resume plays the held tape anyway
command("batchControl", { action = "resume" })
tick(3)
ok(vcr.media == t1 and vcr.playing, "resume plays the held tape without a bonus")
eq(lastState().pauseReason, nil, "reason cleared after resume")
reset()

-- with a bonus the tape plays; entertainment never waits for a bonus
bonusMap["perk.elc"] = 2
t1 = store(tape({ "ELC+10" }))
command("startBatch", { category = "all", autoPause = true })
tick(3)
ok(vcr.media == t1 and vcr.playing, "tape plays when the player has the bonus")
reset()
bonusMap["perk.elc"] = nil
local fun = store(tape({ "BOR-10" }))
command("startBatch", { category = "all", autoPause = true })
tick(3)
ok(vcr.media == fun and vcr.playing, "entertainment tape ignores autoPause")
reset()

-- toggling autoPause during playback stops the tape and holds it in place
t1 = store(tape({ "ELC+10" }))
command("startBatch", { category = "all" })
tick(3)
ok(vcr.media == t1 and vcr.playing, "playing without autoPause")
command("batchControl", { action = "autoPause", value = true })
tick(3)
ok(vcr.media == nil and container:contains(t1), "bonus lost mid-playback: tape ejected back to storage")
st = lastState()
ok(st.phase == "paused" and st.pauseReason == "noBonus" and st.index == 1, "held on the same tape")
command("batchControl", { action = "resume" })
tick(3)
ok(vcr.media == t1 and vcr.playing, "resume replays the held tape")
reset()

-- category filter on the server
local a = store(tape({ "ELC+10" }))
local b = store(tape({ "CRP+10" }))
local c = store(tape({ "BOR-10" }))
command("startBatch", { category = "skill:CRP" })
tick(3)
ok(vcr.media == b, "only the chosen skill category is queued")
reset()
command("startBatch", { category = "skill:ZZZ" })
ok(lastState() == nil, "invalid category does not start a batch")
reset()

-- previous during playback goes back one tape (the eject handler expects "prev")
local p1 = store(tape({ "BOR-10" }, 501))
local p2 = store(tape({ "BOR-10" }, 502))
local p3 = store(tape({ "BOR-10" }, 503))
command("startBatch", { category = "all" })
tick(3)
eq(lastState().index, 1, "first tape playing")
command("batchControl", { action = "next" })
tick(4)
eq(lastState().index, 2, "next advances")
ok(vcr.media ~= nil and vcr.playing, "second tape playing")
command("batchControl", { action = "previous" })
tick(4)
eq(lastState().index, 1, "previous goes back instead of skipping forward")
reset()

-- next / previous while held clear the hold and re-check the next tape
local h1 = store(tape({ "ELC+10" }, 601))
local h2 = store(tape({ "MEC+10" }, 602))
command("startBatch", { category = "all", autoPause = true })
tick(3)
st = lastState()
ok(st.phase == "paused" and st.pauseReason == "noBonus" and st.index == 1, "held on the first tape")
command("batchControl", { action = "next" })
tick(3)
st = lastState()
ok(st.index == 2 and st.phase == "paused" and st.pauseReason == "noBonus", "next lands on the second tape and holds it too")
command("batchControl", { action = "resume" })
tick(3)
ok(vcr.playing and vcr.media == h2, "resume plays only the held tape")
reset()

-- stop while held
local s1 = store(tape({ "ELC+10" }, 701))
command("startBatch", { category = "all", autoPause = true })
tick(3)
command("stopBatch", {})
tick(3)
ok(vcr.media == nil and container:contains(s1), "stop while held leaves the tape in storage")
reset()