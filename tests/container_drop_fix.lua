-- Simulate Kahlua where global next() does not exist.
local _orig_next = _G.next
_G.next = nil

local root = "mods/MyZombieTweaks/common/media/lua/"
local bootCallbacks = {}
local startCallbacks = {}

_G.isServer = function() return false end
_G.isClient = function() return true end
_G.Events = {
    OnGameBoot = { Add = function(fn) bootCallbacks[#bootCallbacks + 1] = fn end },
    OnGameStart = { Add = function(fn) startCallbacks[#startCallbacks + 1] = fn end },
}
_G.ISMouseDrag = { dragging = nil }

local function makeButton(page, container, tooltip)
    local btn = {
        inventory = container,
        tooltip = tooltip,
        target = page,
        page = page,
        mouseOver = false,
        _over = false,
        isDragging = false,
        tooltipVisible = false,
        tooltipUpdates = 0,
        dragSortMoves = 0,
        dragSortOutsides = 0,
        onmouseover = page.onMouseOverButton,
        onmouseoutfunction = page.onMouseOutButton,
    }
    function btn:isMouseOver()
        return self._over
    end
    function btn:getMouseX()
        return 12
    end
    function btn:getMouseY()
        return 14
    end
    function btn:updateTooltip()
        self.tooltipUpdates = self.tooltipUpdates + 1
        self.tooltipVisible = (self:isMouseOver() and self.tooltip ~= nil) and true or false
    end
    function btn:onMouseMove(dx, dy)
        self.dragSortMoves = self.dragSortMoves + 1
        self.mouseOver = self:isMouseOver()
    end
    function btn:onMouseMoveOutside(dx, dy)
        self.dragSortOutsides = self.dragSortOutsides + 1
        self.mouseOver = false
        if self.onmouseoutfunction then
            self.onmouseoutfunction(self.target, self, dx, dy)
        end
    end
    return btn
end

local function makePageClass()
    local cls = {}
    cls.__index = cls

    function cls:onMouseOverButton(button, x, y)
        self.overCalls = (self.overCalls or 0) + 1
        self.mouseOverButton = button
    end

    function cls:onMouseOutButton(button, x, y)
        self.outCalls = (self.outCalls or 0) + 1
        self.mouseOverButton = nil
    end

    function cls:addContainerButton(container, texture, name, tooltip)
        if container and container.noInventory then
            -- Simulates UnifiedCarts NO_BUTTON dummy return.
            return { setTextureRGBA = function() end }
        end
        local btn
        if self.buttonPool and #self.buttonPool > 0 then
            btn = table.remove(self.buttonPool, 1)
            btn.inventory = container
            btn.tooltip = tooltip
            -- Simulates CleanUI ISInventoryPage_DragSort overwriting handlers on every reuse.
            btn.onMouseMove = function(b, dx, dy)
                b.dragSortMoves = b.dragSortMoves + 1
                b.mouseOver = b:isMouseOver()
            end
            btn.onMouseMoveOutside = function(b, dx, dy)
                b.dragSortOutsides = b.dragSortOutsides + 1
                b.mouseOver = false
                if b.onmouseoutfunction then
                    b.onmouseoutfunction(b.target, b, dx, dy)
                end
            end
        else
            btn = makeButton(self, container, tooltip)
        end
        self.backpacks = self.backpacks or {}
        self.backpacks[#self.backpacks + 1] = btn
        return btn
    end

    function cls:canPutIn()
        local container = self.mouseOverButton and self.mouseOverButton.inventory or nil
        return container ~= nil
    end

    function cls:dropItemsInContainer(button)
        if not ISMouseDrag.dragging then
            return false
        end
        if self:canPutIn() then
            -- Simulates DraggedItems:getDropContainer() priority (playerInv checked before playerLoot).
            local pInv = getPlayerInventory(self.player)
            local pLoot = getPlayerLoot(self.player)
            local dropContainer
            if pInv and pInv.mouseOverButton then
                dropContainer = pInv.mouseOverButton.inventory
            elseif pLoot and pLoot.mouseOverButton then
                dropContainer = pLoot.mouseOverButton.inventory
            end
            self.lastDroppedContainer = dropContainer
            self.lastDropSucceeded = (dropContainer == button.inventory)
            return true
        end
        self.lastDropSucceeded = false
        return true
    end

    function cls:isPagelocked()
        return self.locked == true
    end

    function cls:setCapture(v)
        self.captured = v
    end

    function cls:onMouseMove(dx, dy)
        self.mouseOver = true
        if self.moving and self:isPagelocked() then
            self.moving = false
            return
        end
        self.moveContinued = true
    end

    return cls
end

local CleanClass = makePageClass()
local VanillaClass = makePageClass()
_G.ISInventoryPage = CleanClass
_G.CleanUI_Clean_ISInventoryPage = CleanClass
_G.CleanUI_Vanilla_ISInventoryPage = VanillaClass

local invPage = setmetatable({ player = 0, onCharacter = true, backpacks = {}, buttonPool = {}, locked = true }, CleanClass)
local lootPage = setmetatable({ player = 0, onCharacter = false, backpacks = {}, buttonPool = {}, locked = true }, CleanClass)

-- Create one button BEFORE our patch installs (simulates OnCreatePlayer before OnGameStart).
local preBag = { id = "preBag" }
local preBtn = invPage:addContainerButton(preBag, nil, "PreBag", "PreBag Tooltip")

_G.getNumActivePlayers = function() return 1 end
_G.getPlayerInventory = function(n) return n == 0 and invPage or nil end
_G.getPlayerLoot = function(n) return n == 0 and lootPage or nil end

assert(loadfile(root .. "client/MZTContainerDropFix.lua"))()
assert(#bootCallbacks == 1 and #startCallbacks == 1, "expected boot and start hooks")
bootCallbacks[1]()
startCallbacks[1]()
-- Calling install again must be idempotent.
MZTContainerDropFix.install()

-- 1. Existing pre-created button was wrapped on install; dragging over it triggers hover + tooltip
--    even though prerender()/render() never ran (simulates pzopt uiRetained + uiVerify=false).
ISMouseDrag.dragging = { { id = "apple" } }
preBtn._over = true
preBtn:onMouseMove(2, 0)
assert(invPage.mouseOverButton == preBtn, "expected mouseOverButton set on onMouseMove")
assert(preBtn.tooltipVisible == true, "expected backpack tooltip hint visible during drag")
assert(preBtn.dragSortMoves == 1, "expected underlying DragSort onMouseMove called")

-- Moving mouse off hides tooltip and clears mouseOverButton immediately.
preBtn._over = false
preBtn:onMouseMoveOutside(5, 0)
assert(invPage.mouseOverButton == nil, "expected mouseOverButton cleared on mouse out")
assert(preBtn.tooltipVisible == false, "expected tooltip hidden on mouse out")

-- 2. New button added after install + drop WITHOUT prior hover (mouseOverButton == nil)
--    AND with stale mouseOverButton on opposite page!
local bagBtn = invPage:addContainerButton({ id = "backpack" }, nil, "Backpack", "Backpack\n1 / 20")
local lootBtn = lootPage:addContainerButton({ id = "crate" }, nil, "Crate", "Crate\n0 / 50")

-- Simulate dropping onto lootBtn while invPage still has a stale mouseOverButton!
invPage.mouseOverButton = bagBtn
bagBtn._over = false
lootPage.mouseOverButton = nil
lootBtn._over = false
ISMouseDrag.dragging = { { id = "canned_food" } }
lootPage:dropItemsInContainer(lootBtn)
assert(lootPage.lastDropSucceeded == true, "expected drop onto loot container button to succeed")
assert(lootPage.lastDroppedContainer == lootBtn.inventory, "expected dropped container to match lootBtn, not stale invPage button")
assert(lootPage.mouseOverButton == nil, "expected temporary mouseOverButton restored when mouse not over")
assert(invPage.mouseOverButton == nil, "expected stale opposite mouseOverButton cleared")

-- 3. Drop onto backpack icon when mouseOverButton is nil (e.g. fast flick + retained UI).
invPage.mouseOverButton = nil
bagBtn._over = true
invPage:dropItemsInContainer(bagBtn)
assert(invPage.lastDropSucceeded == true, "expected drop onto backpack button to succeed even if mouseOverButton started nil")
assert(invPage.lastDroppedContainer == bagBtn.inventory, "expected dropped container to match backpack")
assert(invPage.mouseOverButton == bagBtn, "expected mouseOverButton kept when mouse is still over button")

-- 4. CleanUI container-reorder drag (button.isDragging == true) must not trigger hover sync or tooltip.
invPage.mouseOverButton = nil
bagBtn.isDragging = true
bagBtn._over = true
bagBtn.tooltipUpdates = 0
bagBtn:onMouseMove(1, 3)
assert(invPage.mouseOverButton == nil, "expected no hover sync while reordering container buttons")
assert(bagBtn.tooltipUpdates == 0, "expected no tooltip update while reordering container buttons")
bagBtn.isDragging = false

-- 5. Pooled button reuse with DragSort handler overwrite must re-wrap cleanly without double calls.
invPage.buttonPool[1] = bagBtn
local reusedBtn = invPage:addContainerButton({ id = "backpack2" }, nil, "Backpack 2", "Backpack 2\n2 / 20")
assert(reusedBtn == bagBtn, "expected pooled button reused")
reusedBtn.dragSortMoves = 0
reusedBtn._over = true
invPage.mouseOverButton = nil
reusedBtn:onMouseMove(1, 1)
assert(reusedBtn.dragSortMoves == 1, "expected pooled button original handler called exactly once")
assert(invPage.mouseOverButton == reusedBtn, "expected pooled button hover synced")
assert(reusedBtn.tooltipVisible == true, "expected pooled button tooltip shown")

-- 6. UnifiedCarts NO_BUTTON dummy return must not error.
local dummy = invPage:addContainerButton({ noInventory = true }, nil, "Cart", nil)
assert(type(dummy) == "table" and dummy.onMouseMove == nil, "expected NO_BUTTON returned untouched")

-- 7. Locked CleanUI page onMouseMove releases capture when moving=true.
invPage.moving = true
invPage.captured = true
invPage.moveContinued = false
invPage:onMouseMove(3, 0)
assert(invPage.moving == false, "expected moving cleared on locked page")
assert(invPage.captured == false, "expected setCapture(false) called on locked page onMouseMove")
assert(invPage.moveContinued == true, "expected locked page onMouseMove to continue normal hover logic")

-- 8. Vanilla class is also patched (CleanUI mode switcher compatibility).
local vanPage = setmetatable({ player = 0, onCharacter = true, backpacks = {}, buttonPool = {} }, VanillaClass)
local vanBtn = vanPage:addContainerButton({ id = "vanBag" }, nil, "VanBag", "VanBag Tip")
vanBtn._over = true
vanBtn:onMouseMove(1, 0)
assert(vanPage.mouseOverButton == vanBtn, "expected Vanilla ISInventoryPage class patched too")
assert(vanBtn.tooltipVisible == true, "expected Vanilla button tooltip updated")

-- 9. Dedicated server environment must safely no-op.
_G.isServer = function() return true end
_G.isClient = function() return false end
local prevBootCount = #bootCallbacks
assert(loadfile(root .. "client/MZTContainerDropFix.lua"))()
assert(#bootCallbacks == prevBootCount, "expected dedicated server load to no-op")

_G.next = _orig_next
print("container_drop_fix: all assertions passed")
