require "ISUI/ISUIElement"
require "MZTCombatTuning"

MZTAmmoHUD = ISUIElement:derive("MZTAmmoHUD")

local REFRESH_MS = 250
local MARGIN_X = 18
local MARGIN_Y = 92

function MZTAmmoHUD:new(playerNum)
    local o = ISUIElement.new(self, 0, 0, 1, 1)
    o.playerNum = playerNum
    o.lastRefresh = 0
    o.currentText = nil
    o:setWantMouseEvents(false)
    return o
end

function MZTAmmoHUD:refresh(player, weapon)
    local now = getTimestampMs()
    if now - self.lastRefresh < REFRESH_MS then return end
    self.lastRefresh = now

    if not weapon or not instanceof(weapon, "HandWeapon") or not weapon:isRanged() then
        self.currentText = nil
        return
    end

    local ammoType = weapon:getAmmoType()
    if not ammoType then
        self.currentText = nil
        return
    end

    local ammoKey = ammoType:getItemKey()
    local loaded = weapon:getCurrentAmmoCount() or 0
    local chamber = 0
    if weapon:haveChamber() and weapon:isRoundChambered() then
        chamber = 1
    end
    local loose = 0
    if ammoKey then
        loose = player:getInventory():getItemCountRecurse(ammoKey) or 0
    end

    local total = MZTCombatTuning.totalAmmo(loaded, chamber, loose)
    self.currentText = getText("IGUI_MyZombieTweaks_AmmoHUD", loaded + chamber, loose, total)
end

function MZTAmmoHUD:render()
    local player = getSpecificPlayer(self.playerNum)
    if not player or player:isDead() then
        self.currentText = nil
        return
    end

    local weapon = player:getPrimaryHandItem()
    if not weapon or not instanceof(weapon, "HandWeapon") or not weapon:isRanged() then
        self.currentText = nil
        return
    end

    self:refresh(player, weapon)
    if not self.currentText then return end

    local font = UIFont.Small
    local textW = getTextManager():MeasureStringX(font, self.currentText)
    local textH = getTextManager():getFontHeight(font)
    local x = getPlayerScreenLeft(self.playerNum) + MARGIN_X
    local y = getPlayerScreenTop(self.playerNum) + MARGIN_Y
    local w = textW + 16
    local h = textH + 8

    self:drawRect(x, y, w, h, 0.68, 0.0, 0.0, 0.0)
    self:drawRectBorder(x, y, w, h, 0.85, 0.55, 0.55, 0.55)
    self:drawText(self.currentText, x + 8, y + 4, 1.0, 1.0, 1.0, 1.0, font)
end

function MZTAmmoHUD.install()
    if MZTAmmoHUD.instance then return end
    local hud = MZTAmmoHUD:new(0)
    hud:addToUIManager()
    MZTAmmoHUD.instance = hud
end
