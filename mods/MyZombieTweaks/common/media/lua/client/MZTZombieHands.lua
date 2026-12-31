--[[
MZTZombieHands - a zombie that gets a weapon no longer throws an error in other mods.

Why: the game fires OnEquipPrimary for every character, also for the armed enemies of the lightsaber mod. The handler of MP Vanilla
Fishing Complete Fix (Workshop 3776009088) asks player:isLocalPlayer(), a method that zombies do not have.

How: zombies get that method; it answers false.
]]--

local function install()
    local meta = IsoZombie and __classmetatables and __classmetatables[IsoZombie.class]
    local methods = meta and meta.__index
    if type(methods) ~= "table" or methods.isLocalPlayer ~= nil then return end
    methods.isLocalPlayer = function() return false end
end

install()
Events.OnGameBoot.Add(install)
