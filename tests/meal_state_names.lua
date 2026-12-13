-- Regression test for evolved-meal names: Food:getName() appends the state "(...)" (already
-- translated by the client language) to the baked English name, so "Game, Onion and Egg Roast"
-- reached the player as "Game, Onion and Egg Roast (<Chinese state>)" and was skipped by the
-- CJK guard. The state must be preserved by the engine and only the base name is rewritten.
-- Also covers the ingredient / recipe words added in 0.3.23.
local LUA_ROOT = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = LUA_ROOT .. "/shared/?.lua;" .. LUA_ROOT .. "/client/?.lua;" .. package.path

Events = setmetatable({}, { __index = function() return { Add = function() end } end })
isClient = function() return true end
isServer = function() return false end
instanceof = function(item, class) return class == "Food" and item.isFood == true end

dofile(LUA_ROOT .. "/shared/MZTL10n.lua")
dofile(LUA_ROOT .. "/shared/TimeScaleMealNameFix.lua")

local CJK = "\229\183\178\231\131\185\233\165\170" -- a Chinese state word
local function hasCJK(s) return s:find("[\228-\233]") ~= nil end

-- Like the engine: stored name + " (state)" on every getName() call.
local function food(base, state)
    local item = { base = base, renames = 0, isFood = true }
    function item:getName() return state and (self.base .. " (" .. state .. ")") or self.base end
    function item:setName(v) self.base = v; self.renames = self.renames + 1 end
    return item
end

local function fix(item) return MZTL10n.fixItem(item, item:getName()) end

-- 1) state suffix in Chinese: base renamed, state kept by the engine, no doubling
local meal = food("Game, Onion and Egg Roast", CJK)
assert(fix(meal) == 1, "meal with CJK state was not renamed")
assert(hasCJK(meal.base) and not meal.base:find("%(") , "state baked into stored name: " .. meal.base)
assert(meal:getName() == meal.base .. " (" .. CJK .. ")", "state lost or doubled: " .. meal:getName())

-- 2) already translated: stays untouched and is not rewritten again
assert(fix(meal) == 0 and meal.renames == 1, "translated meal rewritten again")

-- 3) English state and plain names still work
local en = food("Rabbit and Vegetable Roast", "Cooked")
assert(fix(en) == 1 and hasCJK(en.base) and not en.base:find("%("), "English state: " .. en.base)
local plain = food("Game, Onion and Egg Roast")
assert(fix(plain) == 1 and hasCJK(plain.base), "plain name not translated")

-- 4) other CJK names and unknown English names are left alone
local vanilla = food(CJK .. "\233\157\162\229\140\133", CJK)
assert(fix(vanilla) == 0 and vanilla.renames == 0, "Chinese item name touched")
local hammer = food("Hammer", CJK)
assert(fix(hammer) == 0 and hammer.renames == 0, "unknown name touched")

-- 4b) only Food is touched, and literal parentheses of non-food names survive
local tool = food("Bread (Sliced)"); tool.isFood = false
assert(fix(tool) == 0 and tool.renames == 0, "non-food renamed")
local plate = food("Plate"); plate.isFood = false
assert(fix(plate) == 0, "bare word on a non-food item renamed")

-- 5) the memo is keyed by the base name: states share one translation
local a, b = food("Game, Onion and Egg Roast", "Fresh"), food("Game, Onion and Egg Roast", "Stale")
assert(fix(a) == 1 and fix(b) == 1 and a.base == b.base, "state changed the translation")

-- 6) ingredient food types and recipe words added in 0.3.23
local cases = {
    "Seafood and Poultry Stir-fry", "Sausage and Sauce Savory Pie", "Nut and Honey Sweet Pie",
    "Apple and Citrus Fruit Salad", "Beef and Bean Burrito", "Egg and Bacon Toast", "Sausage Hotdog",
    "Berry Pancakes", "Seed and Nut Muffin", "Honey Waffles", "Poppy Bagel", "Cheese Sesame Bagel",
    "Fruit Bowl of Oatmeal", "Stock and Greens Soup", "Herbal and Roe Stew",
}
for _, name in ipairs(cases) do
    local item = food(name, CJK)
    assert(fix(item) == 1 and hasCJK(item.base), "not translated: " .. name .. " => " .. item.base)
    assert(not item.base:find("%a%a"), "English left over: " .. name .. " => " .. item.base)
end

print("MEAL_STATE_NAMES_TEST_OK")
