--[[
MZTContainerDropFix - keep container-button hover hints and item drag-drop working
when retained UI caching skips ISButton:prerender() / ISButton:render().

In vanilla and CleanUI, container buttons only call updateTooltip() inside
ISButton:prerender() and only invoke onmouseover (which sets page.mouseOverButton)
inside ISButton:render(). Meanwhile ISInventoryPage:dropItemsInContainer(button)
validates drops through self:canPutIn() and DraggedItems:getDropContainer(), both
of which read page.mouseOverButton rather than the dropped button argument.

When a client-side retained UI optimizer (e.g. PZ_Optimization with uiRetained /
uiRetainedChildren / uiRetainedMods and uiVerify=false) replays a cached button
without running its Lua prerender()/render(), dragging items onto a backpack icon
shows no tooltip hint and drops silently fail with mouseOverButton == nil.

This client-only compatibility patch:
1. Syncs button hover (onmouseover -> page.mouseOverButton) and updateTooltip()
   directly from container-button onMouseMove / onMouseMoveOutside input events,
   so hints and drag-legality highlights respond immediately without waiting for
   a cached button redraw.
2. Guarantees ISInventoryPage:dropItemsInContainer(button) sets self.mouseOverButton
   to the target button (and clears any stale mouseOverButton on the opposite page)
   for the duration of the drop check.
3. Releases mouse capture in ISInventoryPage:onMouseMove when a locked CleanUI
   panel cancels self.moving (matching onMouseMoveOutside).
]]--

if isServer and isServer() and not (isClient and isClient()) then
    return
end

MZTContainerDropFix = MZTContainerDropFix or {}
MZTContainerDropFix.VERSION = "0.3.15"

local patchedClasses = setmetatable({}, { __mode = "k" })
local loggedInstalled = false

local function getButtonPage(button)
    if type(button) ~= "table" then
        return nil
    end
    if button._mztPage then
        return button._mztPage
    end
    if button.page then
        return button.page
    end
    local parent = button.parent
    if not parent and type(button.getParent) == "function" then
        parent = button:getParent()
    end
    if parent then
        if parent.inventorypage then
            return parent.inventorypage
        end
        if parent.parent then
            return parent.parent
        end
        if type(parent.getParent) == "function" then
            return parent:getParent()
        end
    end
    return nil
end

local function isButtonMouseOver(button)
    if type(button) ~= "table" or type(button.isMouseOver) ~= "function" then
        return false
    end
    return button:isMouseOver() == true
end

local function syncButtonHover(button)
    if type(button) ~= "table" or button.isDragging then
        return
    end
    local over = isButtonMouseOver(button)
    button.mouseOver = over
    if over then
        local page = getButtonPage(button)
        if page and button.inventory and page.mouseOverButton ~= button then
            if type(button.onmouseover) == "function" then
                local mx = type(button.getMouseX) == "function" and button:getMouseX() or 0
                local my = type(button.getMouseY) == "function" and button:getMouseY() or 0
                button.onmouseover(button.target or page, button, mx, my)
            else
                page.mouseOverButton = button
            end
        end
    end
    if type(button.updateTooltip) == "function" then
        button:updateTooltip()
    end
end

local function mztButtonOnMouseMove(button, dx, dy)
    local orig = button._mztOrigOnMouseMove
    local ret
    if type(orig) == "function" then
        ret = orig(button, dx, dy)
    else
        button.mouseOver = isButtonMouseOver(button)
    end
    syncButtonHover(button)
    return ret
end

local function mztButtonOnMouseMoveOutside(button, dx, dy)
    local orig = button._mztOrigOnMouseMoveOutside
    local ret
    if type(orig) == "function" then
        ret = orig(button, dx, dy)
    else
        button.mouseOver = false
        if type(button.onmouseoutfunction) == "function" then
            button.onmouseoutfunction(button.target, button, dx, dy)
        end
    end

    if not button.isDragging then
        local page = getButtonPage(button)
        if page and page.mouseOverButton == button then
            if type(button.onmouseoutfunction) == "function" then
                button.onmouseoutfunction(button.target or page, button, dx, dy)
            else
                page.mouseOverButton = nil
            end
        end
        if type(button.updateTooltip) == "function" then
            button:updateTooltip()
        end
    end
    return ret
end

local function wrapContainerButton(page, button)
    if type(button) ~= "table" or not button.inventory then
        return button
    end
    button._mztPage = page
    if button.onMouseMove ~= mztButtonOnMouseMove then
        button._mztOrigOnMouseMove = button.onMouseMove
        button.onMouseMove = mztButtonOnMouseMove
    end
    if button.onMouseMoveOutside ~= mztButtonOnMouseMoveOutside then
        button._mztOrigOnMouseMoveOutside = button.onMouseMoveOutside
        button.onMouseMoveOutside = mztButtonOnMouseMoveOutside
    end
    return button
end

local function getOtherInventoryPage(page)
    if type(page) ~= "table" or page.player == nil then
        return nil
    end
    if page.onCharacter then
        return type(getPlayerLoot) == "function" and getPlayerLoot(page.player) or nil
    end
    return type(getPlayerInventory) == "function" and getPlayerInventory(page.player) or nil
end

local function installOnClass(pageClass)
    if type(pageClass) ~= "table" then
        return false
    end
    local state = patchedClasses[pageClass]
    if not state then
        state = {}
        patchedClasses[pageClass] = state
    end

    local changed = false

    if type(pageClass.addContainerButton) == "function" and pageClass.addContainerButton ~= state.addContainerButton then
        local origAdd = pageClass.addContainerButton
        local function wrappedAdd(self, container, texture, name, tooltip, ...)
            local button = origAdd(self, container, texture, name, tooltip, ...)
            return wrapContainerButton(self, button)
        end
        state.addContainerButton = wrappedAdd
        pageClass.addContainerButton = wrappedAdd
        changed = true
    end

    if type(pageClass.dropItemsInContainer) == "function" and pageClass.dropItemsInContainer ~= state.dropItemsInContainer then
        local origDrop = pageClass.dropItemsInContainer
        local function wrappedDrop(self, button, ...)
            local activeDrag = ISMouseDrag ~= nil and ISMouseDrag.dragging ~= nil
            local hasTarget = activeDrag and type(button) == "table" and button.inventory ~= nil
            local prevSelfHover = self.mouseOverButton
            local otherPage = hasTarget and getOtherInventoryPage(self) or nil
            local prevOtherHover = otherPage and otherPage.mouseOverButton or nil
            local touchedSelf = false
            local touchedOther = false

            if hasTarget then
                if otherPage and otherPage ~= self and prevOtherHover ~= nil then
                    otherPage.mouseOverButton = nil
                    touchedOther = true
                end
                if prevSelfHover ~= button then
                    self.mouseOverButton = button
                    touchedSelf = true
                end
            end

            local result = origDrop(self, button, ...)

            if touchedSelf and self.mouseOverButton == button and not isButtonMouseOver(button) then
                self.mouseOverButton = prevSelfHover
            end
            if touchedOther and otherPage.mouseOverButton == nil and prevOtherHover ~= nil and isButtonMouseOver(prevOtherHover) then
                otherPage.mouseOverButton = prevOtherHover
            end
            return result
        end
        state.dropItemsInContainer = wrappedDrop
        pageClass.dropItemsInContainer = wrappedDrop
        changed = true
    end

    if type(pageClass.onMouseMove) == "function" and pageClass.onMouseMove ~= state.onMouseMove then
        local origMove = pageClass.onMouseMove
        local function wrappedMove(self, dx, dy, ...)
            if self.moving and type(self.isPagelocked) == "function" and self:isPagelocked() then
                self.moving = false
                if type(self.setCapture) == "function" then
                    self:setCapture(false)
                end
            end
            return origMove(self, dx, dy, ...)
        end
        state.onMouseMove = wrappedMove
        pageClass.onMouseMove = wrappedMove
        changed = true
    end

    return changed
end

local function patchExistingPage(page)
    if type(page) ~= "table" or type(page.backpacks) ~= "table" then
        return
    end
    for _, button in ipairs(page.backpacks) do
        wrapContainerButton(page, button)
    end
end

local function patchExistingPages()
    if type(getNumActivePlayers) == "function" then
        local count = getNumActivePlayers() or 0
        for playerNum = 0, count - 1 do
            if type(getPlayerInventory) == "function" then
                patchExistingPage(getPlayerInventory(playerNum))
            end
            if type(getPlayerLoot) == "function" then
                patchExistingPage(getPlayerLoot(playerNum))
            end
        end
    else
        if type(getPlayerInventory) == "function" then
            patchExistingPage(getPlayerInventory(0))
        end
        if type(getPlayerLoot) == "function" then
            patchExistingPage(getPlayerLoot(0))
        end
    end
end

function MZTContainerDropFix.install()
    if pcall then
        pcall(require, "ISUI/ISInventoryPage")
    end
    local changed = false
    if installOnClass(ISInventoryPage) then
        changed = true
    end
    if installOnClass(_G.CleanUI_Clean_ISInventoryPage) then
        changed = true
    end
    if installOnClass(_G.CleanUI_Vanilla_ISInventoryPage) then
        changed = true
    end
    patchExistingPages()
    if changed and not loggedInstalled then
        loggedInstalled = true
        print("[MyZombieTweaks:ContainerDrop] Container hover-hint and drop guard active (" .. MZTContainerDropFix.VERSION .. ")")
    end
end

MZTContainerDropFix.install()

if Events then
    if Events.OnGameBoot and Events.OnGameBoot.Add then
        Events.OnGameBoot.Add(MZTContainerDropFix.install)
    end
    if Events.OnGameStart and Events.OnGameStart.Add then
        Events.OnGameStart.Add(MZTContainerDropFix.install)
    end
end
