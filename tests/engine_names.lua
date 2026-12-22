-- 0.3.48: names the engine wraps around a default name or another food name (review findings H1/H2/P1).
local LUA_ROOT = arg[1] or "mods/MyZombieTweaks/common/media/lua"
package.path = LUA_ROOT .. "/shared/?.lua;" .. LUA_ROOT .. "/client/?.lua;" .. package.path
local Z = "\228\184\173" -- CJK marker
isClient = function() return true end
isServer = function() return false end
Events = setmetatable({}, { __index = function() return { Add = function() end } end })
instanceof = function(item, class) return item.class == class end
local texts = {
    IGUI_ItemWithDisplayName = "%1: %2", IGUI_ItemWithDisplayNameNoQuote = "%1 (%2)", IGUI_KeyRingName = "%1 %2" .. Z .. "ring",
    IGUI_SnowGlobeOf = "%1 " .. Z .. " %2", IGUI_PhotoOf = "%1 (%2)", IGUI_LocketText = "%1 (" .. Z .. "%2)", IGUI_ScratchingTicketNameLoser = "%1 (" .. Z .. "lose)",
    IGUI_ScratchingTicketNameWinner = "%1 (" .. Z .. "win %2)", UI_AttachLure_With = Z .. "with",
    Tooltip_food_Bowl = Z .. "bowl%1", Tooltip_food_Slice = Z .. "slice",
    IGUI_AnimalMeat_PrimeCut = "(" .. Z .. "prime)", IGUI_AnimalMeat_Beef = Z .. "beef", IGUI_AnimalMeat_Rabbit = Z .. "rab",
}
getText = function(key, a, b)
    return (texts[key] or key):gsub("%%1", function() return a or "%1" end):gsub("%%2", function() return b or "%2" end) .. ""
end
getTextOrNull = function(key) return texts[key] end
local items = { ["Jig Lure"] = Z .. "jig", ["Rice"] = Z .. "rice", ["Chocolate Cake"] = Z .. "choc" }
local titles = { ["Lawyer"] = Z .. "lawyer", ["Louisville"] = Z .. "lv", ["Big Sale"] = Z .. "sale", ["A Dog"] = Z .. "dog", ["Food"] = Z .. "food" }
local function agent()
    return { text = function(t, itemsOnly) if itemsOnly then return items[t] end return titles[t] end,
        englishName = function(item) return item.english end }
end
MZTNative = agent()
dofile(LUA_ROOT .. "/shared/MZTL10n.lua")
package.loaded["MZTL10n"] = true
dofile(LUA_ROOT .. "/shared/TimeScaleMealNameFix.lua")
dofile(LUA_ROOT .. "/client/MZTEngineNames.lua")

local function item(class, english, name, custom)
    local i = { class = class, english = english, _name = name }
    function i:getName() return self._name end
    function i:setName(n) self._name = n end
    function i:getFullType() return "Base." .. english:gsub(" ", "") .. "" end
    function i:getScriptItem() return { getDisplayName = function() return Z .. english end } end
    function i:isCustomName() return custom == true end
    return i
end
local function check(class, english, name, want, custom)
    local i = item(class, english, name, custom)
    MZTL10n.fixItem(i, name)
    assert(i._name == want, name .. " -> " .. i._name .. " (want " .. want .. ")")
end
local function has(name)
    local i = item("Food", "Bowl", name)
    MZTL10n.fixItem(i, name)
    assert(MZTL10n.hasCJK(i._name) and not i._name:find("%a%a%a%a%a%a"), name .. " -> " .. i._name)
    return i._name
end

check("Item", "ID Card", "ID Card: John Smith", Z .. "ID Card: John Smith")
check("Literature", "Business Card", "Business Card: Ann Lee (Lawyer)", Z .. "Business Card: Ann Lee (" .. Z .. "lawyer)")
check("Literature", "Flier", "Flier: Big Sale", Z .. "Flier: " .. Z .. "sale")
check("Item", "Snow Globe", "Snow Globe of Louisville", Z .. "Snow Globe " .. Z .. " " .. Z .. "lv")
check("Item", "Photograph", "Photograph of A Dog", Z .. "Photograph (" .. Z .. "dog)")
check("Literature", "Stock Certificate", "Stock Certificate (Food)", Z .. "Stock Certificate (" .. Z .. "food)", true)
check("Item", "Locket", "Locket with a Photo of A Dog", Z .. "Locket (" .. Z .. Z .. "dog)")
check("Item", "Fishing Rod", "Fishing Rod with Jig Lure", Z .. "Fishing Rod " .. Z .. "with " .. Z .. "jig")
check("Item", "Ticket", "Ticket - Loser", Z .. "Ticket (" .. Z .. "lose)")
check("Item", "Ticket", "Ticket - Winner 50", Z .. "Ticket (" .. Z .. "win 50)")
check("Item", "KeyRing", "John Smith's Key Ring", "John Smith" .. Z .. "ring")
check("Item", "KeyRing", Z .. " " .. Z .. "'s Key Ring", Z .. " " .. Z .. Z .. "ring")
check("Item", "ID Card", "ID Card: " .. Z, Z .. "ID Card: " .. Z)
check("Item", "ID Card", Z .. "ID Card: " .. Z, Z .. "ID Card: " .. Z)
check("Literature", "Letter", "Big Sale", Z .. "sale")
-- player names stay, also when they start with the default name and whatever was cached before
check("Item", "Duffel Bag", "Duffel Bag (Food)", "Duffel Bag (Food)", true)
check("Item", "Duffel Bag", "Duffel Bag: Tools", "Duffel Bag: Tools", true)
check("Literature", "Notebook", "Food", Z .. "food")
check("Literature", "Notebook", "Food", "Food", true)
check("Literature", "Diary", "Food", "Food", true)
check("Literature", "Diary", "Food", Z .. "food")
check("Item", "Backpack", "Food", "Food", true)
check("Item", "Backpack", "Trip of Doom", "Trip of Doom", true)

-- foods built around another food
has("Bowl of Rabbit and Potato Stew")
assert(has("Bowl of Rice"):find(Z .. "bowl", 1, true))
assert(has("Apple Sweet Pie Slice"):find(Z .. "slice$"))
assert(has("Chocolate Cake Slice"))
has("Coffee Beverage")
has("Rabbit and Potato Stew with Salt")
has("Rabbit and Potato Stew with Salt and Pepper")
assert(has("Beef (Prime Cut)") == Z .. "beef (" .. Z .. "prime)", "the grade must stay")
assert(has("Rabbit Meat (Prime Cut)") == Z .. "rab (" .. Z .. "prime)")
check("Food", "Steak", "Mystery (Prime Cut)", "Mystery (Prime Cut)")
check("Food", "Bowl", "Bowl of Mystery", "Bowl of Mystery")

-- no agent: nothing breaks, key rings and meals still work
MZTNative = nil
check("Item", "ID Card", "ID Card: Jane Roe", "ID Card: Jane Roe")
check("Item", "KeyRing", "Jane Roe's Key Ring", "Jane Roe" .. Z .. "ring")
has("Bowl of Beef Stew")
print("ENGINE_NAMES_TEST_OK")
