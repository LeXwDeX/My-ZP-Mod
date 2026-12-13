--[[
TimeScaleMoveableNameFix - Chinese names for moveable objects (client only).

B42 builds a world object's name as "<GroupName> <CustomName>" and the name is
what the radio window, the disassemble menu and picked-up items show. On a
dedicated server that string is baked in English, and a few vanilla tiles even
carry the literal placeholder `CustomName = CustomName`, producing names such
as "ValuTech CustomName".

The game already ships translations for these names in Moveables.json and
exposes Translator.getMoveableDisplayName(), so this wrapper only:

  1. repairs the `... CustomName` placeholder into a real device name
     ("ValuTech CustomName" -> "ValuTech Radio"),
  2. translates object names at the display points (radio/TV window title),
  3. translates picked-up Moveable item names.

Names that already contain Chinese are never touched. Display only; no object,
item or network data is written.

0.3.16: the item-name part is a provider of the MZTL10n layer (shared/MZTL10n.lua), so
it runs before ISInventoryPane builds its rows and is memoised per kind + name. The
Moveables lookup itself is memoised too, so an item without a translation no longer
pays a Translator call on every pane refresh.
]]--

require "MZTL10n"

local SUFFIXES = { "Radio", "Ham Radio", "Television", "Computer", "Walkie Talkie" }

local hasCJK = MZTL10n.hasCJK

local TEXT_CACHE_LIMIT = 2000
local textCache = {}
local textCacheCount = 0

local function moveableText(name)
    if type(name) ~= "string" or name == "" then return nil end
    local cached = textCache[name]
    if cached == nil then
        local ok, text = pcall(function() return Translator.getMoveableDisplayName(name) end)
        if ok and type(text) == "string" and text ~= "" and text ~= name then
            cached = text
        else
            cached = false
        end
        if textCacheCount >= TEXT_CACHE_LIMIT then
            textCache = {}
            textCacheCount = 0
        end
        textCache[name] = cached
        textCacheCount = textCacheCount + 1
    end
    return cached or nil
end

-- "ValuTech CustomName" -> "ValuTech Radio" (the name that has a translation)
local function repairPlaceholder(name)
    if type(name) ~= "string" then return name end
    local prefix = name:match("^(.-)%s+CustomName$")
    if not prefix or prefix == "" then return name end
    for _, suffix in ipairs(SUFFIXES) do
        local candidate = prefix .. " " .. suffix
        if moveableText(candidate) then
            return candidate
        end
    end
    return name
end

local function translateName(name)
    if type(name) ~= "string" or name == "" or hasCJK(name) then return name end
    local fixed = repairPlaceholder(name)
    return moveableText(fixed) or moveableText(name) or fixed
end

-- 1) Fix the sprite-props name before any UI (disassemble menu, moveables
--    cursor, info panel) reads it.
if ISMoveableSpriteProps and ISMoveableSpriteProps.fromObject and not ISMoveableSpriteProps._tsNameFix then
    ISMoveableSpriteProps._tsNameFix = true
    local original = ISMoveableSpriteProps.fromObject
    function ISMoveableSpriteProps.fromObject(object)
        local props = original(object)
        if props and props.name then
            props.name = repairPlaceholder(props.name)
        end
        return props
    end
end

-- 2) Radio / TV window title comes straight from the device name.
if ISRadioWindow and ISRadioWindow.readFromObject and not ISRadioWindow._tsNameFix then
    ISRadioWindow._tsNameFix = true
    local original = ISRadioWindow.readFromObject
    function ISRadioWindow:readFromObject(playerObj, deviceObject)
        original(self, playerObj, deviceObject)
        if self.title then
            self.title = translateName(self.title)
        end
        return self
    end
end

-- 3) Picked-up furniture keeps the baked English name in the inventory.
--    Real Moveable items get the full translateName(); radios and other devices
--    keep their English device name and are only touched when an exact Moveables
--    translation exists. The key carries the kind because the result depends on it.
MZTL10n.register({
    id = "moveable",
    source = "vanilla",
    priority = 20,
    enabled = MZTL10n.active,
    match = function(item, name)
        -- Nothing to repair and no translation: skip without touching the item.
        if repairPlaceholder(name) == name and not moveableText(name) then return nil end
        return (instanceof(item, "Moveable") and "m" or "i") .. "\1" .. name
    end,
    translate = function(item, name, key)
        if key:sub(1, 1) == "m" then
            return translateName(name)
        end
        return moveableText(repairPlaceholder(name))
    end,
})