--[[
MZTREBounty - killing a creature of Resident Evil BOWs (3860548217) pays shop money (Zamazon, 3816080102).

The creatures live in the game of one player each; the server only has a list of them (global mod data
"REBowsCreatures"). When one dies, that player's game sends "kill" with the online id of the killer, and right after it
"st" with d = true for the creature. The two are joined here, in the order they come. (No creature
is named in "kill": when one player's game reports several deaths at once, two killers can get each other's sum. Never
more money than creatures killed.) Turrets and fire have no killer: no "kill" is sent, nothing is paid. A G that is about to become his next stage pays only when he is dead for good.
Crimson Heads and Parasite Zombies are real zombies with marks the mod puts on them at their death.
Zamazon.Srv.giveMoney puts the money on the shop balance, or gives bills to a player who has none yet.
]]--

if not isServer() then return end

local M = _G.MZTREBounty or {}
_G.MZTREBounty = M

M.CRIMSON, M.PARASITE = 10, 10
M.PAY = {
    rezombiedog = 20, recerberus = 30, redraindeimos = 40, rechimera = 50, rewebspinner = 60, repalehead = 60,
    rehunter = 80, relicker = 100, rehunterbeta = 100, reivy = 100, rehuntergamma = 250, regadult = 400,
    reg1 = 500, reblacktiger = 600, reg2 = 750, relisa = 800, remrx = 1000, renemesis = 1000, reg3 = 1000, retyrant = 1000,
}
M.JOIN_MS = 5000                -- a "kill" without a death this long after it is forgotten

local LOG = "[MyZombieTweaks] "
local SKIN = "REBows_Crimson_"
local kills = {}                -- online id of the player whose game runs the creature -> { { a = killer, t = time }, ... }
local dead = {}                 -- { id, owner, t }: said to be dead in this tick

local function pay(player, amount)
    if not player or not amount or not (Zamazon and Zamazon.Srv and Zamazon.Srv.giveMoney) then return end
    Zamazon.Srv.giveMoney(player, amount)
    sendServerCommand(player, "MyZombieTweaks", "reBounty", { n = amount })
end

local function nextKill(owner, t)
    local list = kills[owner]
    while list and list[1] do
        local k = table.remove(list, 1)
        if t - k.t <= M.JOIN_MS then return k end
    end
end

local function onCommand(module, command, player, args)
    if module ~= "REBows" or not player or type(args) ~= "table" then return end
    local owner, t = player:getOnlineID(), getTimestampMs()
    if command == "kill" then
        kills[owner] = kills[owner] or {}
        table.insert(kills[owner], { a = tonumber(args.a) or -1, t = t })
    elseif command == "evolve" then
        nextKill(owner, t)      -- the first G, beaten: he goes on
    elseif command == "st" and type(args.l) == "table" then
        for _, e in ipairs(args.l) do
            if e.d then table.insert(dead, { id = e.i, owner = owner, t = t }) end
        end
    end
end

-- a tick later: by then the mod has marked the creature as dead, or refused to
local function onTick()
    if #dead == 0 then return end
    local list = dead
    dead = {}
    local all = ModData.exists("REBowsCreatures") and ModData.get("REBowsCreatures").list or {}
    for _, e in ipairs(list) do
        local rec = all[e.id]
        if rec and rec.d and not rec.mztPaid then
            rec.mztPaid = true
            local kill = nextKill(e.owner, e.t)
            if kill and not rec.e then pay(getPlayerByOnlineID(kill.a), M.PAY[rec.t]) end
        end
    end
end

local function zombiePay(z)
    local md = z:getModData()
    if md.REBowsParasite then return M.PARASITE end
    if md.REBowsCrimson then return M.CRIMSON end
    local v = z:getHumanVisual()
    local skin = v and v:getSkinTexture()
    return skin and string.sub(skin, 1, string.len(SKIN)) == SKIN and M.CRIMSON or nil
end

local function onZombieDead(z)
    if not z or not instanceof(z, "IsoZombie") then return end
    local killer = z:getAttackedBy()
    if not killer or not instanceof(killer, "IsoPlayer") then return end
    local amount, md = zombiePay(z), z:getModData()
    if not amount or md.MZTBountyPaid then return end
    md.MZTBountyPaid = true
    pay(killer, amount)
end

Events.OnServerStarted.Add(function()
    if M.on or not getActivatedMods():contains("ResidentEvilBOWs") then return end
    if not (Zamazon and Zamazon.Srv and Zamazon.Srv.giveMoney) then
        print(LOG .. "Resident Evil bounties NOT applied (no Zamazon.Srv.giveMoney)")
        return
    end
    M.on = true
    Events.OnClientCommand.Add(onCommand)
    Events.OnTick.Add(onTick)
    Events.OnZombieDead.Add(onZombieDead)
    print(LOG .. "Resident Evil creatures pay bounties")
end)