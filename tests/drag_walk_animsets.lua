-- Regression test for the drag walk animations MyZombieTweaks ships
-- (common/media/AnimSets/player/draggingBody-*/GrappleBwdDrag*Walk.xml).
--
-- Why they exist: in 42.23 IsoGameCharacter.isDraggingCorpse() also needs the animation
-- variable "isDraggingCorpse", which the drag Idle and Walk nodes set with a FlagWhileAlive
-- event. DBFaster25 (workshop 3393821407) overrides the four Walk files with copies from
-- before that event existed, so the flag drops while the player walks with a corpse;
-- PlayerDraggingCorpse.execute then calls StopAllActionQueue and every queued walk (Area Tasks
-- moving corpses to a container) is cancelled about 0.1 s after it starts.
--
-- Contract: each MZT copy equals the vanilla 42.23 file (snapshot in
-- tests/fixtures/vanilla-42.23-dragwalk) except the one SpeedScale line, which is 1.00
-- (DBFaster25's +25 %). After a game update, refresh the snapshot from the game's
-- media/AnimSets/player and re-run; a vanilla change then shows up here.

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end

local MOD = "mods/MyZombieTweaks/common/media/AnimSets/player/"
local VANILLA = "tests/fixtures/vanilla-42.23-dragwalk/"
local FILES = {
    "draggingBody-HeadEnd-onBack/GrappleBwdDragOnBackWalk.xml",
    "draggingBody-HeadEnd-onFront/GrappleBwdDragOnFrontWalk.xml",
    "draggingBody-LegsEnd-onBack/GrappleBwdDragLegsOnBackWalk.xml",
    "draggingBody-LegsEnd-onFront/GrappleBwdDragLegsOnFrontWalk.xml",
}

local function lines(path)
    local f = io.open(path, "rb")
    assertTrue(f, "missing " .. path)
    local text = f:read("*a")
    f:close()
    local out = {}
    for line in (text .. "\n"):gmatch("(.-)\n") do out[#out + 1] = line end
    return out, text
end

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

for _, rel in ipairs(FILES) do
    local mod, modText = lines(MOD .. rel)
    local vanilla, vanillaText = lines(VANILLA .. rel)
    assertTrue(not modText:find("\r", 1, true), rel .. ": LF line endings like vanilla")
    assertTrue(#mod == #vanilla, rel .. ": same line count as vanilla")
    local speedLines = 0
    for i = 1, #vanilla do
        if trim(vanilla[i]) == "<m_SpeedScale>WalkSpeedGrapple</m_SpeedScale>" then
            speedLines = speedLines + 1
            assertTrue(trim(mod[i]) == "<m_SpeedScale>1.00</m_SpeedScale>", rel .. ": SpeedScale 1.00 at line " .. i)
            assertTrue(mod[i]:match("^%s*") == vanilla[i]:match("^%s*"), rel .. ": indentation kept at line " .. i)
        else
            assertTrue(mod[i] == vanilla[i], rel .. ": line " .. i .. " differs from vanilla 42.23")
        end
    end
    assertTrue(speedLines == 1, rel .. ": vanilla snapshot has exactly one WalkSpeedGrapple line")
    -- the reason these files exist
    local flagEvent = modText:find("<m_EventName>FlagWhileAlive</m_EventName>", 1, true)
    local flagName = modText:find("<m_ParameterValue>isDraggingCorpse</m_ParameterValue>", 1, true)
    assertTrue(flagEvent and flagName and flagName > flagEvent, rel .. ": FlagWhileAlive isDraggingCorpse present")
    assertTrue(vanillaText:find("isDraggingCorpse", 1, true), rel .. ": snapshot is the 42.23 file with the flag")
end

io.write("drag_walk_animsets OK\n")
