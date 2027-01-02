-- Iron Roads (Workshop 3844124759, mod id IronRoads) train removal rules, both sides.
-- Only an admin removes a whole train or a wreck at once. Everybody else takes the
-- last car apart, with the same tools and time as the mod's own wreck dismantling.
-- Server: MZTIronRoadsTrainsServer.lua. Menu: MZTIronRoadsTrainsMenu.lua.

MZTIronRoads = MZTIronRoads or {}
local M = MZTIronRoads

M.DISMANTLE_TIME = 480

function M.isAdmin(player)
    if not isClient() and not isServer() then return true end
    if not player then return false end
    return string.lower(tostring(player:getAccessLevel() or "")) == "admin"
end

-- The mod's own "removeTrain" request carries no car id; ours names the last car.
function M.isDismantle(a)
    return a.op == "removeTrain" and type(a.carId) == "string" and a.carId ~= ""
end

local function install()
    local ok, R = pcall(require, "IR_Core")
    if not ok or type(R) ~= "table" or not R.Stock then return end
    pcall(require, "IR_Actions")
    local action = IR_WorkAction
    if not action or action.mztTrainRules then return end
    action.mztTrainRules = true
    local duration = action.getDuration
    function action:getDuration()
        if M.isDismantle(self) and not self.character:isTimedActionInstant() then return M.DISMANTLE_TIME end
        return duration(self)
    end
end

install()
