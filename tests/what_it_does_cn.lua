-- What It Does panel lines in Chinese. Also run on the game's Lua engine (tests/kahlua/CnTextsKahlua.java).
function isClient() return true end
Events = { OnGameStart = { Add = function() end } }
local given
WID = { linesFor = function() return { { text = given } } end }
dofile("mods/MyZombieTweaks/common/media/lua/client/WhatItDoesCN.lua")
local function shown(text)
    given = text
    return WID.linesFor()[1].text
end
for en, cn in pairs({
    ["Crafting station"] = "制作站",
    ["Used as: hammer, screwdriver"] = "用途：锤子、螺丝刀",
    ["Weapon: damage 1.2-2.5, range 1.1, crit 20%"] = "武器：伤害 1.2-2.5，攻击距离 1.1，暴击率 20%",
    ["Hits up to 3 zombies per swing"] = "每次挥击最多命中 3 个僵尸",
    ["Size: 2 x 1 tiles"] = "尺寸：2 × 1 格",
    ["Bag: holds 20, carried weight -50%"] = "背包：容量 20，负重减少 50%",
    ["Crafting station, unlocks (3 recipes):"] = "制作站，可解锁（3 个配方）：",
    ["Food: hunger -10"] = "食物：饥饿 -10",
    ["Mood: stress -10"] = "心情：压力 -10",
    ["Something new"] = "Something new",
}) do
    local got = shown(en)
    assert(got == cn, en .. " -> " .. tostring(got))
end
