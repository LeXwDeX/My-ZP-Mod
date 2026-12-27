-- Chinese for Dynamic Outposts where its translation files do not reach: panel, names, spoken messages.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
local TEXT = {
    IGUI_CO_CN_N_Rosewood = "RW", IGUI_CO_CN_N_Eastern_open_ground = "EOG", IGUI_CO_CN_Outpost = "%1/%2 post", IGUI_CO_TypeFood = "FOOD",
    IGUI_CO_CN_LStatus = "St", IGUI_CO_CN_DH = "%1D%2H", IGUI_CO_CN_PausedHordeT = "P<%1>", IGUI_CO_CN_ZLeft = "Z%1K%2", IGUI_CO_CN_Fuel = "F%1C%2",
    IGUI_CO_CN_Offline = "(off)", IGUI_CO_CN_Title = "Title", IGUI_CO_CN_Denied = "no", IGUI_CO_CN_SatEnabled = "on %1", IGUI_CO_CN_SatFail = "fail %1",
    IGUI_CO_CN_R_not_nearby = "far", IGUI_CO_MsgInfestationSpreading = "spread %1 at %2", IGUI_CO_MsgAlreadyActive = "active", IGUI_CO_MsgHordeAttacking = "horde %1",
    IGUI_CO_MsgOutpostLostToHordeAbandon = "lost", IGUI_CO_MsgClaimLimitReached = "limit %1 of %2",
}
getTextOrNull = function(k) return TEXT[k] end
getText = function(k, a, b)
    local t = TEXT[k] or k
    local i, j = string.find(t, "%1", 1, true)
    if i and a then t = string.sub(t, 1, i - 1) .. a .. string.sub(t, j + 1) end
    i, j = string.find(t, "%2", 1, true)
    if i and b then t = string.sub(t, 1, i - 1) .. b .. string.sub(t, j + 1) end
    return t
end
local client = true
isClient = function() return client end
isServer = function() return false end
getActivatedMods = function() return { contains = function(_, id) return id == "claimableoutposts_dynamic_hordes" end } end
local said, moodle, start, tick
IsoPlayer = { class = "P" }
local function load()
    said, moodle, start, tick = nil, nil, nil, nil
    __classmetatables = { P = { __index = { Say = function(_, t) said = t end } } }
    Events = { OnGameStart = { Add = function(f) start = f end }, OnTick = { Add = function(f) tick = f end, Remove = function() tick = nil end } }
    ClaimableOutposts = {
        Client = { SetHordeAttackMoodleOverride = function(_, n) moodle = n end, OutpostHUDInstances = {} },
        Config = { AllOutposts = { { id = "a", name = "Rosewood Food Outpost (1, 2)", infestationPoints = { { name = "Eastern open ground" }, { name = "Unknown Place" } } } },
            CityProfiles = { { key = "rosewood", name = "Rosewood" } } },
    }
    dofile(ROOT .. "/client/MZTOutpostsCN.lua")
end
local function eq(got, want) if got ~= want then error("got " .. tostring(got) .. ", want " .. tostring(want), 2) end end

load(); start()
local o = ClaimableOutposts.Config.AllOutposts[1]
eq(o.name, "RW/FOOD post (1, 2)"); eq(o.infestationPoints[1].name, "EOG"); eq(o.infestationPoints[2].name, "Unknown Place"); eq(o.id, "a")
eq(ClaimableOutposts.Config.CityProfiles[1].name, "RW")
ClaimableOutposts.Client.SetHordeAttackMoodleOverride("a", "Rosewood Food Outpost", true); eq(moodle, "RW/FOOD post")
ClaimableOutposts.Client.SetHordeAttackMoodleOverride("a", nil, false); eq(moodle, nil)

local drawn
local class = { title = "Outposts" }
class.__index = class
function class:drawText(t) drawn = t end
function class:drawTextCentre(t) drawn = t end
function class:drawInfoLine(l, v) drawn = l .. "=" .. v end
function class:syncStatusStrip() self.statusStrip = { attackDetail = "Horde: 3 left / 4 killed" } end
local panel = setmetatable({}, class)
tick(); eq(tick ~= nil, true)
ClaimableOutposts.Client.OutpostHUDInstances[0] = panel
tick(); eq(tick, nil)
panel:drawInfoLine("Status:", "2d 5h"); eq(drawn, "St=2D5H")
panel:drawText("Paused (Horde: 1d 2h)"); eq(drawn, "P<1D2H>")
panel:drawText("Zombies: 7 left (2 killed)"); eq(drawn, "Z7K2")
panel:drawText("Generator: Fuel 40% | Cond 90% (Offline)"); eq(drawn, "F40%C90%(off)")
panel:drawText("Something new"); eq(drawn, "Something new")
panel:drawText("Ready"); eq(drawn, "Ready")   -- no text for it in this language
panel:syncStatusStrip(); eq(panel.title, "Title"); eq(panel.statusStrip.attackDetail, "Z3K4"); eq(panel.statusStrip.secondAttackDetail, nil)

local function say(t) __classmetatables.P.__index.Say({}, t); return said end
eq(say("Outpost territory: access denied"), "no"); eq(say("Satellite 3 enabled."), "on 3"); eq(say("Satellite control: not-nearby"), "fail far")
eq(say("Infestation spreading near Rosewood. Threat Level: 2"), "spread RW at 2"); eq(say("Already active."), "active")
eq(say("Horde attacking Rosewood Food Outpost."), "horde RW/FOOD post"); eq(say("Outpost lost to horde. Abandon and claim again."), "lost")
eq(say("Outpost claim limit reached: 4/4"), "limit 4 of 4"); eq(say("Hello."), "Hello.")

client = false; load(); eq(start, nil)   -- single player shares the tables with the server's side
print("OUTPOSTS_CN OK")
