-- The "outpost under attack" icon: beside the status icons, draggable, remembered, back with a right click.
local ROOT = (arg and arg[1]) or "mods/MyZombieTweaks/common/media/lua"
local function eq(got, want) if got ~= want then error("got " .. tostring(got) .. ", want " .. tostring(want), 2) end end
require = function() end
isServer = function() return false end
getActivatedMods = function() return { contains = function() return true end } end
getText = function(k) return k == "IGUI_CO_MoodleHordeAttack" and "horde!" or "bandits!" end
getTexture = function() return "tex" end
UIFont = { Small = 1 }
getTextManager = function() return { getFontHeight = function() return 30 end, MeasureStringX = function(_, _, t) return #t * 20 end } end
getCore = function() return { getScreenWidth = function() return 3840 end, getScreenHeight = function() return 2019 end } end
local column, disk = 3700
UIManager = { getMoodleUI = function() return { getX = function() return column end, getWidth = function() return 130 end } end }
getFileReader = function() return disk and { readLine = function() return disk end, close = function() end } end
getFileWriter = function() return { write = function(_, t) disk = t end, close = function() end } end
local function start()
    ISPanel = {}
    function ISPanel:update() end
    function ISPanel:render() end
    function ISPanel:onMouseUp() self.moving = false end
    function ISPanel:onMouseUpOutside() self.moving = false end
    CO_OutpostAttackMoodlePanel = {}
    ClaimableOutposts = { Client = {} }
    dofile(ROOT .. "/client/MZTOutpostAlert.lua")
end
local function panel(kind)
    local p = { attackKind = kind, x = 0, y = 0, width = 172, height = 104, visible = true, lines = {} }
    for _, n in ipairs({ "X", "Y", "Width", "Height" }) do
        p["get" .. n] = function(s) return s[string.lower(n)] end
        p["set" .. n] = function(s, v) s[string.lower(n)] = v end
    end
    p.isVisible = function(s) return s.visible end
    p.drawTextureScaled = function() end
    p.drawTextCentre = function(s, _, _, y) table.insert(s.lines, y) end
    return setmetatable(p, { __index = CO_OutpostAttackMoodlePanel })
end

start()
local horde, bandit = panel("horde"), panel("bandit")
ClaimableOutposts.Client.HordeAttackMoodle = horde
horde.outpostName = "1 outpost is attacked"
horde:update(); bandit:update()
eq(horde.x + horde.width, 3688); eq(horde.y, 112); eq(horde.width, 428); eq(horde.height, 128)
eq(bandit.x + bandit.width, 3688); eq(bandit.y, 240)
horde:render(); eq(horde.lines[2] - horde.lines[1], 30)
-- a click that did not drag keeps the default place
horde:onMouseUp(0, 0); eq(disk, nil)
-- dragging: not pulled back while moving, kept afterwards, and the second icon follows
horde.moving = true; horde.x, horde.y = 1000, 600
horde:update(); eq(horde.x, 1000)
horde:onMouseUpOutside(0, 0); eq(disk, "1428 600")
horde:update(); bandit:update(); eq(horde.x, 1000); eq(horde.y, 600); eq(bandit.x + bandit.width, 1428); eq(bandit.y, 728)
bandit.moving = true; bandit.y = 828; bandit:onMouseUp(0, 0); horde:update(); eq(horde.y, 700)
-- alone, the bandits' icon takes the first place
horde.visible = false; bandit:update(); eq(bandit.y, 700); horde.visible = true
-- after a restart, and never off the screen
start(); horde = panel("horde"); horde:update(); eq(horde.x + horde.width, 1428); eq(horde.y, 700)
disk = "9999 9999"; start(); horde = panel("horde"); horde:update(); eq(horde.x + horde.width, 3840); eq(horde.y, 2019 - horde.height)
horde:onRightMouseUp(0, 0); horde:update(); eq(horde.x + horde.width, 3688); eq(horde.y, 112)
start(); horde = panel("horde"); horde:update(); eq(horde.y, 112)
column = -5000; horde:update(); eq(horde.x + horde.width, 3688)
print("outpost_alert ok")
