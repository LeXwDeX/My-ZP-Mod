-- Regression tests for MZTSentinelUnlimitedMenu (Junkyard Sentinel: hide the ineffective admin
-- "Unlimited ammo" entry while the sandbox option UnlimitedAmmo is on).
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil).

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local path = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelUnlimitedMenu.lua"
local KEY = "IGUI_SNT_AdminUnlimited"

-- ISContextMenu shape (B42.23): root keeps instanceMap, sub-menus are plain instances;
-- removeOptionByName is the vanilla implementation.
local Menu = {}
Menu.__index = Menu

local function newRoot()
    local root = setmetatable({ options = {}, numOptions = 0, optionPool = {}, instanceMap = {}, subOptionNums = 0 }, Menu)
    root.root = root
    return root
end

function Menu:addOption(name)
    local o = { name = name, id = #self.options + 1 }
    self.options[o.id] = o
    self.numOptions = self.numOptions + 1
    return o
end

function Menu:addSub(opt)
    local root = self.root
    root.subOptionNums = root.subOptionNums + 1
    local sub = setmetatable({ options = {}, numOptions = 0, optionPool = {}, root = root }, Menu)
    root.instanceMap[root.subOptionNums] = sub
    opt.subOption = root.subOptionNums
    return sub
end

function Menu:getSubInstance(num)
    return self.instanceMap[num]
end

function Menu:calcHeight() self.calcCount = (self.calcCount or 0) + 1 end

function Menu:removeOptionByName(optName)
    if #self.options == 0 then return end
    local index = 1
    local isFound = false
    for i, v in ipairs(self.options) do
        index = i
        if v.name == optName then
            table.insert(self.optionPool, v)
            isFound = true
            break
        end
    end
    if not isFound then return end
    for i = index + 1, #self.options do
        self.options[i - 1] = self.options[i]
        self.options[i - 1].id = i - 1
    end
    self.options[#self.options] = nil
    self.numOptions = self.numOptions - 1
    self:calcHeight()
end

local function names(menu)
    local t = {}
    for _, o in ipairs(menu.options) do t[#t + 1] = o.name end
    return table.concat(t, "|")
end

-- world menu like SNT_Client: turret > admin > "this turret" > entries
local function buildWorldMenu(dupes)
    local root = newRoot()
    root:addOption("Walk to")
    local tur = root:addSub(root:addOption("Turret"))
    tur:addOption("Pick up")
    local adm = tur:addSub(tur:addOption("Admin"))
    adm:addOption("Owner")
    local this = adm:addSub(adm:addOption("This turret"))
    this:addOption("Range")
    this:addOption(KEY)
    if dupes then this:addOption(KEY) end
    this:addOption("Invulnerable")
    adm:addOption("Refill")
    return root, this
end

local sandbox
local texts
local lines
local realPrint = print
local function warnings(substr)
    local n = 0
    for _, l in ipairs(lines) do if l:find(substr, 1, true) then n = n + 1 end end
    return n
end

local function reset()
    SNT = nil
    SNTMinePanel = nil
    Events = nil
    _G.MZTSentinelUnlimitedMenu = nil
    _G.getPlayerContextMenu = nil
    sandbox = { UnlimitedAmmo = true }
    texts = {}
    lines = {}
    getText = function(k) return texts[k] or k end
    print = function(s) lines[#lines + 1] = tostring(s) end
end

local function installSNT()
    SNT = { opt = function(name) return sandbox[name] end }
end

local function loadPatch(label)
    local chunk, err = loadfile(path)
    assertTrue(chunk, label .. ": " .. tostring(err))
    return chunk()
end

local function fireFill(handlers, root, test)
    for _, fn in ipairs(handlers) do fn(0, root, {}, test) end
end

local function eventsRecorder()
    local fill, boot, start = {}, {}, {}
    Events = {
        OnFillWorldObjectContextMenu = { Add = function(fn) fill[#fill + 1] = fn end },
        OnGameBoot = { Add = function(fn) boot[#boot + 1] = fn end },
        OnGameStart = { Add = function(fn) start[#start + 1] = fn end },
    }
    return fill, boot, start
end

-- 1. SentinelTurrets not installed, no Events: loads silently, nothing created
reset()
loadPatch("no SNT")
assertEq(SNT, nil, "SNT not created")
assertEq(#lines, 0, "silent without SentinelTurrets")

-- 2. sandbox on: the entry disappears from the nested admin menu, the rest stays in order
reset()
installSNT()
local fill = eventsRecorder()
loadPatch("installed")
assertEq(#fill, 1, "world menu handler registered once")
local root, this = buildWorldMenu(false)
fireFill(fill, root, false)
assertEq(names(this), "Range|Invulnerable", "entry removed, order kept")
assertEq(this.numOptions, 2, "numOptions decremented")
assertEq(this.options[2].id, 2, "ids renumbered")
assertEq(names(root), "Walk to|Turret", "top level untouched")
assertEq(names(root.instanceMap[1]), "Pick up|Admin", "turret menu untouched")
assertEq(names(root.instanceMap[2]), "Owner|This turret|Refill", "admin menu untouched")
assertEq(warnings("hidden"), 1, "one log line on first removal")
local root2 = buildWorldMenu(false)
fireFill(fill, root2, false)
assertEq(warnings("hidden"), 1, "log line only once")

-- 3. sandbox off: upstream behaviour, entry stays
sandbox.UnlimitedAmmo = false
local root3, this3 = buildWorldMenu(false)
fireFill(fill, root3, false)
assertEq(names(this3), "Range|" .. KEY .. "|Invulnerable", "off: entry stays")
sandbox.UnlimitedAmmo = nil
fireFill(fill, root3, false)
assertEq(names(this3), "Range|" .. KEY .. "|Invulnerable", "option missing: entry stays")
sandbox.UnlimitedAmmo = "true"
fireFill(fill, root3, false)
assertEq(names(this3), "Range|" .. KEY .. "|Invulnerable", "only boolean true counts")
sandbox.UnlimitedAmmo = true
fireFill(fill, root3, false)
assertEq(names(this3), "Range|Invulnerable", "switched on again: removed")

-- 4. query call (test == true) does nothing
local root4, this4 = buildWorldMenu(false)
fireFill(fill, root4, true)
assertEq(names(this4), "Range|" .. KEY .. "|Invulnerable", "test=true: untouched")

-- 5. duplicates are all removed, no endless loop
local root5, this5 = buildWorldMenu(true)
fireFill(fill, root5, false)
assertEq(names(this5), "Range|Invulnerable", "both duplicates removed")

-- 6. drone / mortar setting is a different key and stays
reset()
installSNT()
fill = eventsRecorder()
loadPatch("drone")
local rootD = newRoot()
local setD = rootD:addSub(rootD:addOption("Settings"))
setD:addOption("IGUI_SNT_DR_SetUnlimited")
setD:addOption(KEY)
fireFill(fill, rootD, false)
assertEq(names(setD), "IGUI_SNT_DR_SetUnlimited", "drone/mortar entry kept, standard entry removed")

-- 7. the entry is matched by its translated text
reset()
texts[KEY] = "UNLIMITED-TEXT"
installSNT()
fill = eventsRecorder()
loadPatch("translated")
local rootT = newRoot()
rootT:addOption("UNLIMITED-TEXT")
rootT:addOption(KEY)
fireFill(fill, rootT, false)
assertEq(names(rootT), KEY, "translated name removed, untranslated key is another entry")

-- 8. sub-menu cycle and bad shapes do not break the world menu
reset()
installSNT()
fill = eventsRecorder()
loadPatch("shapes")
local rootC = newRoot()
local subC = rootC:addSub(rootC:addOption("Loop"))
subC:addOption(KEY)
subC.options[2] = nil
subC.options[1].subOption = 1
subC:addOption(KEY)
local lookups = 0
local plainLookup = rootC.getSubInstance
rootC.getSubInstance = function(self, num) lookups = lookups + 1; return plainLookup(self, num) end
fireFill(fill, rootC, false)
assertEq(warnings("failed"), 0, "cycle handled")
assertTrue(lookups <= 3, "each menu is visited once, no loop (lookups=" .. lookups .. ")")
assertEq(names(subC), "", "entries inside the cycle removed")
fireFill(fill, {}, false)
fireFill(fill, { options = {}, getSubInstance = function() end }, false)
fireFill(fill, nil, false)
assertEq(warnings("failed"), 0, "bad roots ignored silently")

-- 9. a sub-menu number without an instance is skipped
local rootN = newRoot()
local oN = rootN:addOption("Ghost")
oN.subOption = 99
rootN:addOption(KEY)
fireFill(fill, rootN, false)
assertEq(names(rootN), "Ghost", "missing instance skipped, entry removed")

-- 10. a failing removal is reported once and does not propagate
reset()
installSNT()
fill = eventsRecorder()
loadPatch("failing")
local rootF = newRoot()
rootF:addOption(KEY)
rootF.removeOptionByName = function() error("boom") end
fireFill(fill, rootF, false)
fireFill(fill, rootF, false)
assertEq(warnings("failed"), 1, "failure reported once")

-- 11. SNT.opt raising counts as off
reset()
installSNT()
SNT.opt = function() error("no sandbox yet") end
fill = eventsRecorder()
loadPatch("opt error")
local rootE = newRoot()
rootE:addOption(KEY)
fireFill(fill, rootE, false)
assertEq(names(rootE), KEY, "opt error: entry stays")

-- 12. "My objects" panel: wraps openMenu, strips from the player's menu, passes everything through
reset()
installSNT()
local pctx = newRoot()
_G.getPlayerContextMenu = function(p) assertEq(p, 0, "player 0"); return pctx end
local origArgs
local calls = 0
SNTMinePanel = {}
function SNTMinePanel.openMenu(self, r)
    calls = calls + 1
    origArgs = { self, r }
    pctx:addOption("Show on map")
    pctx:addOption(KEY)
    pctx:addOption("Delete")
    return "ret"
end
local origOpen = SNTMinePanel.openMenu
fill = eventsRecorder()
loadPatch("panel")
assertTrue(SNTMinePanel.openMenu ~= origOpen, "openMenu wrapped")
local self1, row1 = {}, { row = "t" }
local ret1 = SNTMinePanel.openMenu(self1, row1)
assertEq(ret1, "ret", "return value passed through")
assertEq(calls, 1, "original called once")
assertTrue(origArgs[1] == self1 and origArgs[2] == row1, "original got self and row")
assertEq(names(pctx), "Show on map|Delete", "panel menu stripped")

-- 12b. sandbox off: panel menu untouched
sandbox.UnlimitedAmmo = false
pctx = newRoot()
SNTMinePanel.openMenu({}, {})
assertEq(names(pctx), "Show on map|" .. KEY .. "|Delete", "off: panel entry stays")

-- 12c. loading again does not wrap twice
sandbox.UnlimitedAmmo = true
local wrapped = SNTMinePanel.openMenu
loadPatch("panel again")
assertTrue(SNTMinePanel.openMenu == wrapped, "not wrapped twice")
assertEq(#fill, 1, "world handler not registered twice")
pctx = newRoot()
calls = 0
SNTMinePanel.openMenu({}, {})
assertEq(calls, 1, "original still called once")

-- 12d. errors of the original are not swallowed
SNTMinePanel = {}
function SNTMinePanel.openMenu() error("upstream broke") end
_G.MZTSentinelUnlimitedMenu = nil
fill = eventsRecorder()
loadPatch("panel error")
local okE, errE = pcall(SNTMinePanel.openMenu, {}, {})
assertTrue(not okE and tostring(errE):find("upstream broke", 1, true), "original error propagates")

-- 12e. no getPlayerContextMenu: no error
SNTMinePanel = {}
function SNTMinePanel.openMenu() end
_G.MZTSentinelUnlimitedMenu = nil
_G.getPlayerContextMenu = nil
fill = eventsRecorder()
loadPatch("no ctx fn")
SNTMinePanel.openMenu({}, {})

-- 13. panel class defined after load: installed on game boot; warning once if it never shows up
reset()
installSNT()
local fill13, boot13, start13 = eventsRecorder()
loadPatch("late")
assertEq(#boot13 + #start13, 2, "boot and start hooks registered")
assertEq(warnings("NOT applied"), 0, "no warning at load")
start13[1]()
assertEq(warnings("NOT applied"), 1, "warning once when the game is ready without the panel")
start13[1]()
assertEq(warnings("NOT applied"), 1, "no second warning")

reset()
installSNT()
local fill14, boot14, start14 = eventsRecorder()
loadPatch("late class")
SNTMinePanel = { openMenu = function() end }
local o14 = SNTMinePanel.openMenu
boot14[1]()
assertTrue(SNTMinePanel.openMenu ~= o14, "class patched once it exists")
start14[1]()
assertEq(warnings("NOT applied"), 0, "no warning when the class showed up")

-- 14. SentinelTurrets not installed at all: hooks stay silent
reset()
local fill15, boot15, start15 = eventsRecorder()
loadPatch("no SNT hooks")
boot15[1](); start15[1]()
assertEq(#lines, 0, "nothing printed without SentinelTurrets")

-- 15. dedicated server: nothing is registered
reset()
isServer = function() return true end
local fill16 = eventsRecorder()
installSNT()
loadPatch("server")
assertEq(#fill16, 0, "no world menu handler on the server")
isServer = nil

print = realPrint
_G.next = origNext
realPrint("OK mzt_sentinel_unlimited_menu")
