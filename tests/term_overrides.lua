-- Regression test for the 0.3.20 wording overrides: "Carbine" is shown as 短步枪 and
-- "Fruit Punch" as 什锦果汁 instead of the transliterations 卡宾枪 / 宾治, and the MZT CN
-- files (which load last) never reintroduce the old words.
local dir = "mods/MyZombieTweaks/common/media/lua/shared/Translate/CN/"
local files = { "ItemName", "Recipes", "ContextMenu", "Tooltip", "Sandbox", "UI", "IG_UI", "Fluids", "Moveables" }

local function read(name)
    local f = assert(io.open(dir .. name .. ".json", "rb"))
    local s = f:read("*a")
    f:close()
    return s
end

local function fail(msg) error("ASSERTION FAILED: " .. msg) end

local BAD = { "\229\141\161\229\174\190", "\229\174\190\230\180\187" } -- 卡宾, 宾治
local all = {}
for _, name in ipairs(files) do
    local text = read(name)
    all[name] = text
    for _, word in ipairs(BAD) do
        if text:find(word, 1, true) then fail(name .. ".json still contains " .. word) end
    end
end

local function has(file, key, value)
    local pattern = "\"" .. key:gsub("%p", "%%%0") .. "\"%s*:%s*\"" .. value:gsub("%p", "%%%0") .. "\""
    if not all[file]:find(pattern) then fail(file .. ": " .. key .. " is not \"" .. value .. "\"") end
end

has("ItemName", "Base.M1Carbine", "M1\231\159\173\230\173\165\230\158\170")
has("ItemName", "Base.AssaultRifleM4", "M4\231\159\173\230\173\165\230\158\170")
has("Fluids", "Fluid_Name_JuiceFruitpunch", "\228\187\128\233\148\166\230\158\156\230\177\129")
has("ContextMenu", "ContextMenu_Guns93Naming_Carbine", "\231\159\173\230\173\165\230\158\170")

print("term_overrides: ok")
