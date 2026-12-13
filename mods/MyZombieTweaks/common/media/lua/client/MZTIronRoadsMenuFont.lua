--[[
MZTIronRoadsMenuFont - make the Iron Roads (Workshop 3844124759, mod id
IronRoads) context menus and tooltips use the game's own font.

Iron Roads draws its "铁道生存" context menu, build sub-menus, tooltips and
sandbox combo popups with a private bitmap face (CabChinese.fnt) when the
mod language is Chinese, because it assumes the vanilla font lacks Simplified
glyphs. On a Chinese client the vanilla font already has them, so the menu ends
up in a different, larger typeface than every neighbouring entry.

IronRoads.CabTypeface(forName, choice) is looked up dynamically by IR_MenuText
as CabTypeface(false, choice). This patch wraps it and returns nil for that
call only (forName == false); IR_MenuText then falls back to the vanilla draw
path. Cab instruments, the seat UI (called with no argument) and map labels
(forName == true) keep the private face. Texts stay Chinese: only the face
changes, not the mod's language choice.
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

local MARK = "mztMenuFontWrapper"

local function install()
    local ok, R = pcall(require, "IR_Core")
    if not ok or type(R) ~= "table" then return false end
    local original = R.CabTypeface
    if type(original) ~= "function" then return false end
    if original == R[MARK] then return true end
    local wrapper = function(forName, choice)
        if forName == false then return nil end
        return original(forName, choice)
    end
    R.CabTypeface = wrapper
    R[MARK] = wrapper
    print("[MyZombieTweaks] IronRoads menu font: using vanilla face")
    return true
end

local function onStart()
    install()
end

if not install() and Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then Events.OnGameBoot.Add(onStart) end
    if Events.OnGameStart and Events.OnGameStart.Add then Events.OnGameStart.Add(onStart) end
end
