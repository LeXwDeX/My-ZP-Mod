--[[
MZTSentinelUnlimitedMenu - Junkyard Sentinel (Workshop 3810406718, mod id
SentinelTurrets): hide the admin "Unlimited ammo" menu entry of the standard
turrets while the sandbox option UnlimitedAmmo is on.

Rifle, shotgun, sniper, harpoon and universal turrets decide on the server with
rec.unlimited = cfg.unlimited or d.unlimited == true (SNT_Server.lua), where
cfg.unlimited is the sandbox option. With the option on a turret never needs
ammunition, whatever the per-turret flag says. The admin entry
"IGUI_SNT_AdminUnlimited" only toggles d.unlimited, so then it does nothing and
shows "unchecked" while the turret is in fact unlimited.

The entry exists in two places, both built by upstream code that is not
patchable in place, so it is removed with the vanilla
ISContextMenu:removeOptionByName once the menu is built:
  - the admin sub-menu of the turret's right-click menu: after the whole world
    menu is filled (OnFillWorldObjectContextMenu, this mod loads last);
  - the "My objects" panel (SNTMinePanel:openMenu): right after the original
    built its menu.
With the sandbox option off the entry stays as upstream has it. Drone towers and
mortars use their own setting (IGUI_SNT_DR_SetUnlimited) and are not touched.
]]--

if isServer and isServer() then
    return
end

local KEY = "IGUI_SNT_AdminUnlimited"
local MARK = "mztUnlimitedMenuWrapper"
local MAX_DEPTH = 8
local MAX_REMOVE = 4

local M = _G.MZTSentinelUnlimitedMenu or {}
_G.MZTSentinelUnlimitedMenu = M

local logged = false
local failed = false
local panelWarned = false

local function sandboxUnlimited()
    if type(SNT) ~= "table" or type(SNT.opt) ~= "function" then return false end
    local ok, value = pcall(SNT.opt, "UnlimitedAmmo")
    return ok and value == true
end

local function hasOption(menu, name)
    for _, o in ipairs(menu.options) do
        if type(o) == "table" and o.name == name then return true end
    end
    return false
end

-- Removes every entry called `name` from `menu` and from all its sub-menus.
-- Sub-menus are looked up through the root (that is where upstream keeps them).
local function strip(menu, root, name, seen, depth)
    if type(menu) ~= "table" or type(menu.options) ~= "table" or seen[menu] or depth > MAX_DEPTH then
        return 0
    end
    seen[menu] = true
    local subs = {}
    for _, o in ipairs(menu.options) do
        if type(o) == "table" and o.subOption then subs[#subs + 1] = o.subOption end
    end
    local removed = 0
    while removed < MAX_REMOVE and hasOption(menu, name) do
        menu:removeOptionByName(name)
        removed = removed + 1
    end
    for _, num in ipairs(subs) do
        removed = removed + strip(root:getSubInstance(num), root, name, seen, depth + 1)
    end
    return removed
end

function M.hide(root)
    if type(root) ~= "table" or type(root.getSubInstance) ~= "function"
        or type(root.removeOptionByName) ~= "function" or not sandboxUnlimited() then
        return 0
    end
    local ok, removed = pcall(strip, root, root, getText(KEY), {}, 0)
    if not ok then
        if not failed then
            failed = true
            print("[MyZombieTweaks] SentinelTurrets unlimited-ammo menu hide failed: " .. tostring(removed))
        end
        return 0
    end
    if removed > 0 and not logged then
        logged = true
        print("[MyZombieTweaks] SentinelTurrets: admin unlimited-ammo menu entry hidden (sandbox UnlimitedAmmo is on)")
    end
    return removed
end

local function onFillMenu(playerNum, context, worldObjects, test)
    if test then return end
    M.hide(context)
end

local function patchMinePanel()
    local C = _G.SNTMinePanel
    if type(C) ~= "table" or type(C.openMenu) ~= "function" then return false end
    if C.openMenu == C[MARK] then return true end
    local original = C.openMenu
    local function openMenu(self, r)
        local result = original(self, r)
        if type(getPlayerContextMenu) == "function" then
            M.hide(getPlayerContextMenu(0))
        end
        return result
    end
    C.openMenu = openMenu
    C[MARK] = openMenu
    return true
end

function M.install()
    if not M.filled and Events and Events.OnFillWorldObjectContextMenu
        and Events.OnFillWorldObjectContextMenu.Add then
        M.filled = true
        Events.OnFillWorldObjectContextMenu.Add(onFillMenu)
    end
    return patchMinePanel()
end

-- SentinelTurrets is loaded by now: a "My objects" panel that is still not
-- patchable means the upstream layout changed, so say it once.
local function onReady()
    if not M.install() and not panelWarned and type(SNT) == "table" then
        panelWarned = true
        print("[MyZombieTweaks] SentinelTurrets unlimited-ammo menu hide NOT applied to the My objects panel")
    end
end

M.install()

if Events and not M.eventsRegistered then
    M.eventsRegistered = true
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(M.install) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onReady) end
end

return M
