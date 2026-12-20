-- Regression tests for MZTSkillTooltipDescription (skill tooltip never shows a raw
-- IGUI_perks_..._Description key). Runs under Lua 5.1 with Kahlua simulation.

_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSkillTooltipDescription.lua"

-- Translation table: vanilla keys use the perk id; the translation mod only has
-- per-level texts under its own names.
local T = {
    ["IGUI_perks_Sprinting_Description"] = "SPRINT-DESC",
    ["IGUI_perks_Husbandry_Description"] = "HUSB-DESC 50%",
    ["IGUI_perks_Running_Description2"] = "+15% sprint",
    ["IGUI_perks_Axe_Description"] = "AXE-DESC",
}
function getTextOrNull(k) return T[k] end
function getText(k) return T[k] or k end

local printed = {}
print = function(s) printed[#printed + 1] = s end

local hooks
local function reset(serverOnly)
    MZTSkillTooltipDescription = nil
    hooks = {}
    Events = {
        OnGameBoot = { Add = function(fn) hooks[#hooks + 1] = fn end },
        OnGameStart = { Add = function(fn) hooks[#hooks + 1] = fn end },
    }
    isServer = function() return serverOnly == true end
    isClient = function() return serverOnly ~= true end
end

local function perk(id) return { getId = function() return id end } end

-- A stand-in for the translation mod's override: maps the id to its own key.
local ALIAS = { Sprinting = "Running", Husbandry = "Animal Care" }
local function modUpdateTooltip(self, lvl)
    local id = self.perk:getId()
    local key = ALIAS[id] or id
    self.message = "NAME lvl " .. (lvl + 1) .. " <LINE> unlocked"
    self.message = self.message .. " <LINE><LINE> " .. getText("IGUI_perks_" .. key .. "_Description")
    local levelText = getTextOrNull("IGUI_perks_" .. key .. "_Description" .. (lvl + 1))
    if levelText then self.message = self.message .. " <LINE><LINE> " .. levelText end
    self.message = self.message .. " <LINE> boost"
end

local function load()
    local chunk, err = loadfile(path)
    assertTrue(chunk, err)
    chunk()
end

-- 1. Server only: nothing installed
reset(true)
ISSkillProgressBar = { updateTooltip = modUpdateTooltip }
load()
assertEq(ISSkillProgressBar.updateTooltip, modUpdateTooltip, "server does not wrap")
assertEq(#hooks, 0, "server registers no hooks")

-- 2. Missing alias key replaced by the perk id description; level text kept
reset()
ISSkillProgressBar = { updateTooltip = modUpdateTooltip }
load()
local bar = { perk = perk("Sprinting") }
ISSkillProgressBar.updateTooltip(bar, 1)
assertEq(bar.message, "NAME lvl 2 <LINE> unlocked <LINE><LINE> SPRINT-DESC <LINE><LINE> +15% sprint <LINE> boost", "Running fixed")
assertTrue(not string.find(bar.message, "IGUI_perks_", 1, true), "no raw key left")

-- 3. Key with a space and a % in the replacement
bar = { perk = perk("Husbandry") }
ISSkillProgressBar.updateTooltip(bar, 0)
assertEq(bar.message, "NAME lvl 1 <LINE> unlocked <LINE><LINE> HUSB-DESC 50% <LINE> boost", "Animal Care fixed, % kept")

-- 4. Existing description untouched
bar = { perk = perk("Axe") }
ISSkillProgressBar.updateTooltip(bar, 0)
assertEq(bar.message, "NAME lvl 1 <LINE> unlocked <LINE><LINE> AXE-DESC <LINE> boost", "Axe unchanged")

-- 5. Custom perk with no description at all: empty paragraph dropped
bar = { perk = perk("Lockpicking") }
ISSkillProgressBar.updateTooltip(bar, 0)
assertEq(bar.message, "NAME lvl 1 <LINE> unlocked <LINE> boost", "missing paragraph dropped")

-- 6. Perk without getId: paragraph dropped, no error
assertEq(MZTSkillTooltipDescription.repair({ perk = {} }, "A <LINE><LINE> IGUI_perks_X_Description <LINE> b"),
    "A <LINE> b", "no getId handled")
assertEq(MZTSkillTooltipDescription.repair({ perk = { getId = function() error("x") end } }, "IGUI_perks_X_Description"),
    "", "getId error handled")

-- 7. repair keeps non-strings and clean messages as they are
local M = MZTSkillTooltipDescription
assertEq(M.repair({}, nil), nil, "nil message")
assertEq(M.repair({}, "plain"), "plain", "clean message")

-- 8. Idempotent: hooks do not wrap twice
local wrapped = ISSkillProgressBar.updateTooltip
for i = 1, #hooks do hooks[i]() end
assertEq(ISSkillProgressBar.updateTooltip, wrapped, "hooks keep the same wrapper")

-- 9. Translation mod replaces the function after load: the boot hook wraps it
reset()
local function vanilla(self, lvl)
    self.message = "V <LINE><LINE> " .. getText("IGUI_perks_" .. self.perk:getId() .. "_Description")
end
ISSkillProgressBar = { updateTooltip = vanilla }
load()
ISSkillProgressBar.updateTooltip = modUpdateTooltip
for i = 1, #hooks do hooks[i]() end
bar = { perk = perk("Sprinting") }
ISSkillProgressBar.updateTooltip(bar, 1)
assertTrue(string.find(bar.message, "SPRINT-DESC", 1, true), "late override wrapped")
assertTrue(not string.find(bar.message, "IGUI_perks_", 1, true), "late override has no raw key")

-- 10. No ISSkillProgressBar yet: no error, installs from the hook
reset()
ISSkillProgressBar = nil
load()
ISSkillProgressBar = { updateTooltip = modUpdateTooltip }
for i = 1, #hooks do hooks[i]() end
bar = { perk = perk("Sprinting") }
ISSkillProgressBar.updateTooltip(bar, 0)
assertTrue(string.find(bar.message, "SPRINT-DESC", 1, true), "installed from hook")

-- 11. repair error: message kept, warning printed once
reset()
ISSkillProgressBar = { updateTooltip = modUpdateTooltip }
load()
local realRepair = MZTSkillTooltipDescription.repair
MZTSkillTooltipDescription.repair = function() error("boom") end
printed = {}
bar = { perk = perk("Axe") }
ISSkillProgressBar.updateTooltip(bar, 0)
ISSkillProgressBar.updateTooltip(bar, 0)
assertEq(bar.message, "NAME lvl 1 <LINE> unlocked <LINE><LINE> AXE-DESC <LINE> boost", "message kept on error")
assertEq(#printed, 1, "warning printed once")
MZTSkillTooltipDescription.repair = realRepair

io.stdout:write("skill_tooltip_description: OK\n")
