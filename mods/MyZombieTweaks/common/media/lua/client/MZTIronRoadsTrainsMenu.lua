-- Iron Roads (Workshop 3844124759, mod id IronRoads) train menu for players who are not
-- admins: "remove the whole train" becomes "take the last car apart", and "remove the
-- damaged train directly" is not offered. Rules: MZTIronRoadsTrains.lua (the server checks
-- them again).

local M = MZTIronRoads
if M.Menu and M.Menu.installed then return end
local Menu = {}
M.Menu = Menu

local R, H, L

local function dismantle(player, a)
    ISTimedActionQueue.add(IR_WorkAction:new(player, "removeTrain", "", "", 2, 1, a.x, a.y, 0, 0,
        a.trainId, 1, 1, a.x, a.y, nil, a.carId, a.consistKey))
end

local function change(option)
    local a = option.param1
    local car = a.selected and a.selected[#a.selected]
    if not car or a.carId then return end
    option.name = getText("IGUI_MZT_IronRoads_Dismantle", L.text(R.Stock[car.kind].name), car.id)
    option.onSelect = dismantle
    option.param1 = { op = a.op, trainId = a.trainId, consistKey = a.consistKey, x = a.x, y = a.y, carId = car.id }
    H.bind(option, { car }, a.color)
end

-- The entry sits in a sub-menu and can also be copied to the top as a shortcut.
function Menu.walk(menu, depth)
    if not menu or depth > 6 then return end
    for _, option in ipairs(menu.options or {}) do
        if type(option.param1) == "table" and option.param1.op == "removeTrain" then change(option) end
        if option.subOption then Menu.walk(menu:getSubMenu(option.subOption), depth + 1) end
    end
end

local function onMenu(index, context, _, test)
    if test then return end
    local player = getSpecificPlayer(index)
    if player and not M.isAdmin(player) then Menu.walk(context, 1) end
end

local function install()
    local ok, core = pcall(require, "IR_Core")
    if not ok or type(core) ~= "table" or not core.Stock then return end
    -- Loaded first, so that its menu handler runs before ours.
    pcall(require, "IR_World")
    pcall(require, "IR_WreckUI")
    local okH, selection = pcall(require, "IR_Selection")
    local okL, language = pcall(require, "IR_Language")
    if not okH or not okL or type(selection) ~= "table" or type(language) ~= "table" or not IR_WorkAction then return end
    R, H, L = core, selection, language
    Menu.installed = true
    local ui = R.WreckUI
    if ui and type(ui.menu) == "function" then
        local original = ui.menu
        function ui.menu(player, menu, train, car, actions, vehicle)
            actions = actions or {}
            original(player, menu, train, car, actions, vehicle)
            local option = actions.RemoveWreckDirect
            if option and not M.isAdmin(player) then
                menu:removeOptionByName(option.name)
                actions.RemoveWreckDirect = nil
            end
        end
    end
    Events.OnFillWorldObjectContextMenu.Add(onMenu)
end

install()
