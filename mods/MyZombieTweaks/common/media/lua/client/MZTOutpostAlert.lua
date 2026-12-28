-- Dynamic Outposts (Workshop 3791152383): its "outpost under attack" icon sits at a fixed place at the top right, under the
-- game's own status icons, and at large font sizes its lines run into each other. Here it stands left of the status icons
-- and can be dragged; a right click puts it back. The place is kept on this computer (Zomboid/Lua/MZTOutpostAlert.txt).
if isServer() or not getActivatedMods():contains("claimableoutposts_dynamic_hordes") then return end
require "ClaimableOutposts_HordeMoodle"
local Panel = CO_OutpostAttackMoodlePanel
if not Panel then return end

local FILE, ICON, GAP = "MZTOutpostAlert.txt", 64, 12
local place -- { right, y } once the player has dragged it
local loaded

local function load()
    loaded = true
    local reader = getFileReader(FILE, false)
    if not reader then return end
    local right, y = string.match(reader:readLine() or "", "^(%-?%d+) (%-?%d+)$")
    reader:close()
    if right then place = { right = tonumber(right), y = tonumber(y) } end
end
local function save()
    local writer = getFileWriter(FILE, true, false)
    if not writer then return end
    writer:write(place and (place.right .. " " .. place.y) or "default")
    writer:close()
end

local function title(panel) return getText(panel.attackKind == "bandit" and "IGUI_CO_MoodleBanditAttack" or "IGUI_CO_MoodleHordeAttack") end
local function above(panel) -- the horde's icon when both are shown
    local horde = ClaimableOutposts.Client.HordeAttackMoodle
    if panel.attackKind == "bandit" and horde and horde:isVisible() then return horde:getHeight() end
    return 0
end
local function clamp(v, low, high) return math.max(low, math.min(v, high)) end

function Panel:update()
    ISPanel.update(self)
    if not loaded then load() end
    self.moveWithMouse = true
    local tm = getTextManager()
    local line = tm:getFontHeight(UIFont.Small)
    local text = math.max(tm:MeasureStringX(UIFont.Small, title(self)), self.outpostName and tm:MeasureStringX(UIFont.Small, self.outpostName) or 0)
    local w, h = math.max(ICON, text) + 8, ICON + 4 + line * 2
    if self:getWidth() ~= w then self:setWidth(w) end
    if self:getHeight() ~= h then self:setHeight(h) end
    if self.moving then return end
    local sw, sh = getCore():getScreenWidth(), getCore():getScreenHeight()
    local right, y = sw - GAP, 112
    if place then
        right, y = place.right, place.y
    else
        local icons = UIManager.getMoodleUI(0)
        -- some mods move the status icons off the screen and draw their own in the same column
        if icons then right = (icons:getX() > sw / 2 and icons:getX() or sw - 10 - icons:getWidth()) - GAP end
    end
    local x = math.floor(clamp(right - w, 0, math.max(0, sw - w)))
    y = math.floor(clamp(y + above(self), 0, math.max(0, sh - h)))
    if self:getX() ~= x then self:setX(x) end
    if self:getY() ~= y then self:setY(y) end
end

function Panel:render()
    if not self:isVisible() then return end
    ISPanel.render(self)
    self.texture = self.texture or getTexture(self.texturePath)
    if self.texture then self:drawTextureScaled(self.texture, math.floor((self.width - ICON) / 2), 0, ICON, ICON, 1, 1, 1, 1) end
    self:drawTextCentre(title(self), self.width / 2, ICON + 2, 1, 0.25, 0.25, 1, UIFont.Small)
    if self.outpostName then
        self:drawTextCentre(self.outpostName, self.width / 2, ICON + 2 + getTextManager():getFontHeight(UIFont.Small), 1, 1, 1, 0.85, UIFont.Small)
    end
end

local function dropped(name)
    local base = ISPanel[name]
    Panel[name] = function(self, x, y)
        local was = self.moving
        base(self, x, y)
        if was then
            place = { right = math.floor(self:getX() + self:getWidth()), y = math.floor(self:getY() - above(self)) }
            save()
        end
    end
end
dropped("onMouseUp")
dropped("onMouseUpOutside")
function Panel:onRightMouseUp()
    self.moving = false
    place = nil
    save()
    return true
end
