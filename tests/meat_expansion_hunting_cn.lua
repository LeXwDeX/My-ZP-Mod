-- Simulate Kahlua where global next() does not exist.
local _orig_next = _G.next
_G.next = nil

local eventListeners = {}
local function makeEvent(name)
    eventListeners[name] = {}
    return {
        Add = function(fn)
            eventListeners[name][#eventListeners[name] + 1] = fn
        end,
    }
end

Events = {
    OnGameStart = makeEvent("OnGameStart"),
    onFillSearchIconContextMenu = makeEvent("onFillSearchIconContextMenu"),
    OnFillInventoryObjectContextMenu = makeEvent("OnFillInventoryObjectContextMenu"),
    OnFillWorldObjectContextMenu = makeEvent("OnFillWorldObjectContextMenu"),
}

function isServer() return false end
function isClient() return true end

MeatExpansionHunting = {
    Animals = {
        ["MeatExpansion.Tracks_Beaver"] = { key = "Beaver", displayName = "Beaver" },
        ["MeatExpansion.Tracks_GrizzlyBear"] = { key = "GrizzlyBear", displayName = "Grizzly Bear" },
    },
    weaponLoaded = function(weapon)
        if not weapon then return false, "No firearm equipped." end
        if weapon.jammed then return false, "The firearm is jammed." end
        return true, nil
    end,
    getWeaponProfile = function(player, weapon, animal)
        local ok, reason = MeatExpansionHunting.weaponLoaded(weapon)
        if not ok then
            return { canFire = false, reason = reason }
        end
        return {
            canFire = true,
            canKill = false,
            chance = 0.72,
            shred = false,
            reason = "This firearm may be too weak for this animal.",
        }
    end,
}

MEH_ISHunt = {}
function MEH_ISHunt:perform()
    self.character:Say(self.rawSay)
end

dofile("mods/MyZombieTweaks/common/media/lua/client/MeatExpansionHuntingCN.lua")

-- 1. weaponLoaded & getWeaponProfile reason translation
local ok, reason = MeatExpansionHunting.weaponLoaded(nil)
assert(ok == false and reason == "未装备枪械。", "Expected translated unloaded reason, got: " .. tostring(reason))

local ok2, reason2 = MeatExpansionHunting.weaponLoaded({ jammed = true })
assert(ok2 == false and reason2 == "枪械已卡壳。", "Expected translated jammed reason, got: " .. tostring(reason2))

local profile = MeatExpansionHunting.getWeaponProfile({}, {}, {})
assert(profile.canFire == true and profile.reason == "这把枪威力可能不足以击杀该动物。", "Expected translated profile reason")

-- 2. Search icon context menu (Hunt + Leave + tooltip)
local huntTooltip = {
    name = "Hunt Beaver",
    description = "Aiming 8 | No firearm equipped.",
}
function huntTooltip:setName(v) self.name = v end
function huntTooltip:setDescription(v) self.description = v end

local context = {
    options = {
        { name = "Hunt Beaver", toolTip = huntTooltip },
        { name = "Leave Beaver" },
        { name = "Hunt UnrelatedThing", toolTip = { name = "Hunt UnrelatedThing", description = "Aiming 5" } },
    },
}
for _, fn in ipairs(eventListeners.onFillSearchIconContextMenu) do
    fn(context)
end
assert(context.options[1].name == "狩猎海狸", "Hunt option failed: " .. tostring(context.options[1].name))
assert(huntTooltip.name == "狩猎海狸", "Hunt tooltip name failed: " .. tostring(huntTooltip.name))
assert(huntTooltip.description == "瞄准 8 | 未装备枪械。", "Hunt tooltip desc failed: " .. tostring(huntTooltip.description))
assert(context.options[2].name == "放弃狩猎海狸", "Leave option failed: " .. tostring(context.options[2].name))
assert(context.options[3].name == "Hunt UnrelatedThing", "Unrelated option must not be touched")

-- 3. Armed hunt tooltip with chance & warnings
local armedDesc = MZTMeatExpansionHuntingCN.translateHuntTooltipDesc(
    "Aiming 6 | M9 手枪 | Estimated chance: 72% | WARNING: this shot may destroy usable meat. | WARNING: this firearm may be too weak."
)
assert(
    armedDesc == "瞄准 6 | M9 手枪 | 预计命中率：72% | 警告：此枪可能毁坏可用肉块。 | 警告：此枪威力可能不足。",
    "Armed desc failed: " .. tostring(armedDesc)
)

-- 4. Butcher context menu (inventory & world)
local butcherTooltip = {
    name = "Butcher Grizzly Bear",
    description = "Requires a knife suitable for butchering. Meat remaining: 14",
}
function butcherTooltip:setName(v) self.name = v end
function butcherTooltip:setDescription(v) self.description = v end

local invContext = {
    options = {
        { name = "Butcher Grizzly Bear", toolTip = butcherTooltip },
    },
}
for _, fn in ipairs(eventListeners.OnFillInventoryObjectContextMenu) do
    fn(0, invContext, {})
end
assert(invContext.options[1].name == "屠宰灰熊", "Butcher option failed")
assert(butcherTooltip.name == "屠宰灰熊", "Butcher tooltip name failed")
assert(butcherTooltip.description == "需要一把适合屠宰的刀具。剩余肉量：14", "Butcher tooltip desc failed: " .. tostring(butcherTooltip.description))

assert(
    MZTMeatExpansionHuntingCN.translateButcherTooltipDesc("Cut one portion at a time. Meat remaining: 5")
        == "每次切下一份肉。剩余肉量：5",
    "Butcher ready desc failed"
)

-- 5. MEH_ISHunt:perform speech line translation
local function makeCharacter()
    local c = { line = nil }
    function c:Say(text) self.line = text end
    function c:getSayLine() return self.line end
    return c
end

local c1 = makeCharacter()
MEH_ISHunt.perform({ character = c1, rawSay = "Clean hit. Beaver down." })
assert(c1.line == "精准命中！海狸倒下了。", "Clean hit failed: " .. tostring(c1.line))

local c2 = makeCharacter()
MEH_ISHunt.perform({ character = c2, rawSay = "Hit, but the shot wasn't enough to bring it down." })
assert(c2.line == "命中了，但威力不足以将其击倒。", "Weak hit failed: " .. tostring(c2.line))

local c3 = makeCharacter()
MEH_ISHunt.perform({ character = c3, rawSay = "Missed the Grizzly Bear." })
assert(c3.line == "没打中灰熊。", "Miss failed: " .. tostring(c3.line))

_G.next = _orig_next
print("meat_expansion_hunting_cn.lua: ALL PASSED")
