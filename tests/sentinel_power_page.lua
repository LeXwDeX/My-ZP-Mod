-- Regression tests for the font-aware Junkyard Sentinel "Utilities" (power) page (MZTSentinelPowerPage):
-- the children follow the panel size every frame; for the Small font heights 14/16 (normal), 26 and 38 (big font option),
-- CN and EN texts (EN measured both at 0.6 and at 1.0 of the font height per letter) and several panel sizes, no text runs
-- out of its box or the panel, no two texts overlap, no text sits on a button, the boxes end above "Show range";
-- list rows, name double-click and part clicks from the real sizes; the graph line has no gaps on steep parts;
-- stable layout over frames, recalculation on resize / font change, failure fallback (logged once), idempotent install.
-- Runs under Lua 5.1 with Kahlua simulation (_G.next = nil). MZT_BUDGET=1 prints the layout numbers.

local origNext = _G.next
_G.next = nil

local function assertTrue(cond, msg)
    if not cond then error("ASSERTION FAILED: " .. tostring(msg)) end
end
local function assertEq(actual, expected, msg)
    if actual ~= expected then
        error("ASSERTION FAILED: " .. tostring(msg) .. " (expected=" .. tostring(expected) .. ", actual=" .. tostring(actual) .. ")")
    end
end

local PAGE_PATH = "mods/MyZombieTweaks/common/media/lua/client/MZTSentinelPowerPage.lua"
local BUDGET = os.getenv("MZT_BUDGET") == "1"

-- ---- fonts and text ---------------------------------------------------------
local fS, fM, fL = 14, 20, 24
local ASCII_F = 1.0
local function units(s)
    local n = 0
    for i = 1, #s do
        local b = s:byte(i)
        if b < 0x80 then n = n + ASCII_F elseif b >= 0xC0 then n = n + 1 end
    end
    return n
end
UIFont = { Small = "Small", Medium = "Medium", Large = "Large" }
local function fh(f) if f == "Medium" then return fM elseif f == "Large" then return fL end return fS end
function getTextManager()
    return {
        getFontHeight = function(_, f) return fh(f) end,
        MeasureStringX = function(_, f, s) return math.ceil(units(s) * fh(f)) end,
    }
end
local function textW(f, s) return math.ceil(units(s) * fh(f)) end
function isServer() return false end
local TRS = {}
TRS.cn = {
    IGUI_SNT_PW_Away = "相距 %1 格",
    IGUI_SNT_PW_BatsBack = "%1 块汽车电池",
    IGUI_SNT_PW_Built = "已建造",
    IGUI_SNT_PW_Cab = "电池柜",
    IGUI_SNT_PW_CabDesc = "用汽车电池储存电力 (8 块电池，每块 1 kWh)。右键放入或取出电池。每个逆变器最多 2 个。",
    IGUI_SNT_PW_CabN = "电池柜 %1",
    IGUI_SNT_PW_Cabs = "电池柜",
    IGUI_SNT_PW_Calm = "无风",
    IGUI_SNT_PW_Charge = "电量",
    IGUI_SNT_PW_Cloudy = "多云",
    IGUI_SNT_PW_DefName = "电力 %1",
    IGUI_SNT_PW_Dismantle = "拆除",
    IGUI_SNT_PW_DismantleCheat = "作弊建造：不返还材料",
    IGUI_SNT_PW_DismantleTip = "可返还：%1",
    IGUI_SNT_PW_DragHint = "将汽车电池拖入",
    IGUI_SNT_PW_Empty = "已耗尽",
    IGUI_SNT_PW_Full = "已充满",
    IGUI_SNT_PW_FullBy = "%1 充满",
    IGUI_SNT_PW_FullDay = "一天以上才能充满",
    IGUI_SNT_PW_Ground = "只能放在地面",
    IGUI_SNT_PW_Here = "此处",
    IGUI_SNT_PW_HintIndoor = "%1 块太阳能板在屋顶下 - 无阳光",
    IGUI_SNT_PW_HintMore = "基地耗电大于发电",
    IGUI_SNT_PW_HintNight = "电池可撑到 %1 - 日出 %2",
    IGUI_SNT_PW_HintNightOk = "电池可撑到日出（%1）",
    IGUI_SNT_PW_HintNoBat = "无电池 - 仅在发电充足时供电",
    IGUI_SNT_PW_HintNoGrid = "当前游戏版本无法将电力输送到基地",
    IGUI_SNT_PW_HintOff = "已关闭 - 电池仅充电",
    IGUI_SNT_PW_Inv = "逆变器",
    IGUI_SNT_PW_InvDesc = "挂在墙上 (室内也可)，像发电机一样把储存的电力供给周围的基地。15 格内的太阳能板、风力涡轮机和电池柜都归它管。参见“电力”标签页。",
    IGUI_SNT_PW_InvNear = "另一个逆变器太近 (15 格内)",
    IGUI_SNT_PW_KWh = "%1 kWh",
    IGUI_SNT_PW_Last24 = "最近 24 小时",
    IGUI_SNT_PW_LastsDay = "可维持一天以上",
    IGUI_SNT_PW_LastsUntil = "可维持到 %1",
    IGUI_SNT_PW_LeftOver = "盈余",
    IGUI_SNT_PW_Limit = "此处的逆变器已连接足够数量的此类部件 (%1)",
    IGUI_SNT_PW_LowMsg = "%1: 电量低 (%2)",
    IGUI_SNT_PW_Made = "发电",
    IGUI_SNT_PW_MenuCab = "电池柜（%1/%2，%3，%4 kWh）",
    IGUI_SNT_PW_MenuGives = "%1 (%2)",
    IGUI_SNT_PW_MenuInv = "电力：%1（%2，%3 kWh）",
    IGUI_SNT_PW_NeedTool = "需要: %1",
    IGUI_SNT_PW_NeedWall = "需要墙壁 (格子的北侧或西侧)",
    IGUI_SNT_PW_Night = "夜晚",
    IGUI_SNT_PW_NoBatteries = "无电池",
    IGUI_SNT_PW_NoCabs = "没有电池柜",
    IGUI_SNT_PW_NoHistory = "收集中...",
    IGUI_SNT_PW_NoInverter = "%1 格内没有逆变器",
    IGUI_SNT_PW_NoSystems = "暂无电力 - 请建造逆变器（建造页签 - 电力）",
    IGUI_SNT_PW_NotLoaded = "（未加载 - 上次已知数据）",
    IGUI_SNT_PW_NothingUses = "当前没有设备用电",
    IGUI_SNT_PW_Now = "当前",
    IGUI_SNT_PW_Off = "关",
    IGUI_SNT_PW_On = "开",
    IGUI_SNT_PW_OpenTab = "打开电力窗口",
    IGUI_SNT_PW_Outdoor = "需要开阔天空: 室外，上方无遮挡",
    IGUI_SNT_PW_Parts = "部件",
    IGUI_SNT_PW_PartsHint = "点击一行：高亮显示",
    IGUI_SNT_PW_PickOne = "请在左侧选择一个系统",
    IGUI_SNT_PW_Powers = "供电 %1 格",
    IGUI_SNT_PW_Removed = "已拆除",
    IGUI_SNT_PW_Rename = "重命名",
    IGUI_SNT_PW_RenameHint = "点击“重命名”（或双击名称）即可命名",
    IGUI_SNT_PW_Save = "保存",
    IGUI_SNT_PW_ShowRange = "显示范围",
    IGUI_SNT_PW_Shown = "显示 5 秒",
    IGUI_SNT_PW_Solar = "太阳能板",
    IGUI_SNT_PW_SolarDesc = "日照下发电 (正午 0.4 kW，阴雨天减少，夜间为零)。需放在室外且上方无遮挡。每个逆变器最多 12 个。",
    IGUI_SNT_PW_Solars = "太阳能板",
    IGUI_SNT_PW_StateEmpty = "无电",
    IGUI_SNT_PW_StateOff = "已关闭",
    IGUI_SNT_PW_StateOn = "供电中",
    IGUI_SNT_PW_Steady = "稳定",
    IGUI_SNT_PW_Stored = "%1 / %2 kWh",
    IGUI_SNT_PW_Storm = "风暴",
    IGUI_SNT_PW_SumIn = "发电 %1 - 耗电 %2 = 充入电池 %3",
    IGUI_SNT_PW_SumOff = "发电 %1 - 全部充入电池",
    IGUI_SNT_PW_SumOut = "发电 %1 - 耗电 %2 = 取自电池 %3",
    IGUI_SNT_PW_SunWind = "日照 %1 - 风速 %2 km/h",
    IGUI_SNT_PW_Sunny = "晴天",
    IGUI_SNT_PW_TagCharging = "充电中",
    IGUI_SNT_PW_TagDraining = "放电中",
    IGUI_SNT_PW_TagFull = "已满",
    IGUI_SNT_PW_TagIdle = "稳定",
    IGUI_SNT_PW_TagNoPower = "无电",
    IGUI_SNT_PW_TagNone = "无",
    IGUI_SNT_PW_TagOff = "关",
    IGUI_SNT_PW_TagUsing = "用电中",
    IGUI_SNT_PW_ThingsOn = "%1 件设备开启",
    IGUI_SNT_PW_TileBase = "基地",
    IGUI_SNT_PW_TileBatteries = "电池",
    IGUI_SNT_PW_TileMaking = "发电",
    IGUI_SNT_PW_Today = "今天",
    IGUI_SNT_PW_TurnOff = "关闭",
    IGUI_SNT_PW_TurnOn = "开启",
    IGUI_SNT_PW_TurnedOff = "逆变器已关闭",
    IGUI_SNT_PW_TurnedOn = "逆变器已开启",
    IGUI_SNT_PW_UseDryer = "烘干机",
    IGUI_SNT_PW_UseFreezer = "冷冻柜",
    IGUI_SNT_PW_UseFridge = "冰箱",
    IGUI_SNT_PW_UseLight = "灯光",
    IGUI_SNT_PW_UseMicro = "微波炉",
    IGUI_SNT_PW_UseOther = "其他",
    IGUI_SNT_PW_UseRadio = "收音机",
    IGUI_SNT_PW_UseStove = "炉灶",
    IGUI_SNT_PW_UseTv = "电视",
    IGUI_SNT_PW_UseWasher = "洗衣机",
    IGUI_SNT_PW_Used = "耗电",
    IGUI_SNT_PW_UsingNow = "当前用电",
    IGUI_SNT_PW_Wind = "风力涡轮机",
    IGUI_SNT_PW_WindDesc = "有风时昼夜发电 (约 0.3 kW，暴风时最高 1 kW)。高两层：需放在室外且上方无遮挡。每个逆变器最多 4 个。",
    IGUI_SNT_PW_Winds = "风力涡轮机",
    IGUI_SNT_PW_Windy = "有风",
}
TRS.en = {
    IGUI_SNT_PW_Away = "%1 sq. away",
    IGUI_SNT_PW_BatsBack = "%1 car batteries",
    IGUI_SNT_PW_Built = "Built",
    IGUI_SNT_PW_Cab = "Battery cabinet",
    IGUI_SNT_PW_CabDesc = "Stores the power in car batteries (8 batteries, 1 kWh each). Right-click to put batteries in or take them out. Up to 2 for one inverter.",
    IGUI_SNT_PW_CabN = "Cabinet %1",
    IGUI_SNT_PW_Cabs = "Battery cabinets",
    IGUI_SNT_PW_Calm = "calm",
    IGUI_SNT_PW_Charge = "Charge",
    IGUI_SNT_PW_Cloudy = "cloudy",
    IGUI_SNT_PW_DefName = "Power %1",
    IGUI_SNT_PW_Dismantle = "Dismantle",
    IGUI_SNT_PW_DismantleCheat = "Built with cheat: nothing comes back",
    IGUI_SNT_PW_DismantleTip = "You get back: %1",
    IGUI_SNT_PW_DragHint = "drag car batteries in",
    IGUI_SNT_PW_Empty = "empty",
    IGUI_SNT_PW_Full = "full",
    IGUI_SNT_PW_FullBy = "full by %1",
    IGUI_SNT_PW_FullDay = "full in more than a day",
    IGUI_SNT_PW_Ground = "Only on the ground",
    IGUI_SNT_PW_Here = "here",
    IGUI_SNT_PW_HintIndoor = "%1 solar panel(s) under a roof - no sun",
    IGUI_SNT_PW_HintMore = "The base uses more than it makes",
    IGUI_SNT_PW_HintNight = "Batteries last until %1 - sunrise %2",
    IGUI_SNT_PW_HintNightOk = "Batteries last until sunrise (%1)",
    IGUI_SNT_PW_HintNoBat = "No batteries - power only while it makes enough",
    IGUI_SNT_PW_HintNoGrid = "This game version does not let the power reach the base",
    IGUI_SNT_PW_HintOff = "Switched off - the batteries only charge",
    IGUI_SNT_PW_Inv = "Inverter",
    IGUI_SNT_PW_InvDesc = "Hangs on a wall (indoors too) and gives the stored power to the base around it, like a generator. Solar panels, wind turbines and battery cabinets within 15 squares belong to it. See the Power tab.",
    IGUI_SNT_PW_InvNear = "Another inverter is too close (15 squares)",
    IGUI_SNT_PW_KWh = "%1 kWh",
    IGUI_SNT_PW_Last24 = "Last 24 hours",
    IGUI_SNT_PW_LastsDay = "lasts more than a day",
    IGUI_SNT_PW_LastsUntil = "lasts until %1",
    IGUI_SNT_PW_LeftOver = "left over",
    IGUI_SNT_PW_Limit = "The inverter here has enough of these already (%1)",
    IGUI_SNT_PW_LowMsg = "%1: power low (%2)",
    IGUI_SNT_PW_Made = "made",
    IGUI_SNT_PW_MenuCab = "Battery cabinet (%1/%2, %3, %4 kWh)",
    IGUI_SNT_PW_MenuGives = "%1 (%2)",
    IGUI_SNT_PW_MenuInv = "Power: %1 (%2, %3 kWh)",
    IGUI_SNT_PW_NeedTool = "Needs: %1",
    IGUI_SNT_PW_NeedWall = "Needs a wall (north or west side of the square)",
    IGUI_SNT_PW_Night = "night",
    IGUI_SNT_PW_NoBatteries = "no batteries",
    IGUI_SNT_PW_NoCabs = "No battery cabinet",
    IGUI_SNT_PW_NoHistory = "collecting...",
    IGUI_SNT_PW_NoInverter = "No inverter within %1 squares",
    IGUI_SNT_PW_NoSystems = "No power yet - build an inverter (Build tab, Power)",
    IGUI_SNT_PW_NotLoaded = "(not loaded - last known)",
    IGUI_SNT_PW_NothingUses = "Nothing uses power now",
    IGUI_SNT_PW_Now = "now",
    IGUI_SNT_PW_Off = "off",
    IGUI_SNT_PW_On = "on",
    IGUI_SNT_PW_OpenTab = "Open power window",
    IGUI_SNT_PW_Outdoor = "Needs open sky: outdoors, nothing above",
    IGUI_SNT_PW_Parts = "Parts",
    IGUI_SNT_PW_PartsHint = "click a line: it lights up",
    IGUI_SNT_PW_PickOne = "Pick a system on the left",
    IGUI_SNT_PW_Powers = "powers %1 squares",
    IGUI_SNT_PW_Removed = "Taken apart",
    IGUI_SNT_PW_Rename = "Rename",
    IGUI_SNT_PW_RenameHint = "click Rename (or double-click the name) to give it a name",
    IGUI_SNT_PW_Save = "Save",
    IGUI_SNT_PW_ShowRange = "Show range",
    IGUI_SNT_PW_Shown = "shown for 5 s",
    IGUI_SNT_PW_Solar = "Solar panel",
    IGUI_SNT_PW_SolarDesc = "Gives power in the sun (0.4 kW at noon, less in clouds and rain, nothing at night). Outdoors with nothing above it. Up to 12 for one inverter.",
    IGUI_SNT_PW_Solars = "Solar panels",
    IGUI_SNT_PW_StateEmpty = "no power",
    IGUI_SNT_PW_StateOff = "switched off",
    IGUI_SNT_PW_StateOn = "supplying power",
    IGUI_SNT_PW_Steady = "steady",
    IGUI_SNT_PW_Stored = "%1 / %2 kWh",
    IGUI_SNT_PW_Storm = "storm",
    IGUI_SNT_PW_SumIn = "%1 made - %2 used = %3 into the batteries",
    IGUI_SNT_PW_SumOff = "%1 made - all into the batteries",
    IGUI_SNT_PW_SumOut = "%1 made - %2 used = %3 taken from the batteries",
    IGUI_SNT_PW_SunWind = "Sun %1 - Wind %2 km/h",
    IGUI_SNT_PW_Sunny = "sunny",
    IGUI_SNT_PW_TagCharging = "charging",
    IGUI_SNT_PW_TagDraining = "draining",
    IGUI_SNT_PW_TagFull = "full",
    IGUI_SNT_PW_TagIdle = "steady",
    IGUI_SNT_PW_TagNoPower = "no power",
    IGUI_SNT_PW_TagNone = "none",
    IGUI_SNT_PW_TagOff = "off",
    IGUI_SNT_PW_TagUsing = "using",
    IGUI_SNT_PW_ThingsOn = "%1 things on",
    IGUI_SNT_PW_TileBase = "Base",
    IGUI_SNT_PW_TileBatteries = "Batteries",
    IGUI_SNT_PW_TileMaking = "Making",
    IGUI_SNT_PW_Today = "Today",
    IGUI_SNT_PW_TurnOff = "Turn off",
    IGUI_SNT_PW_TurnOn = "Turn on",
    IGUI_SNT_PW_TurnedOff = "Inverter off",
    IGUI_SNT_PW_TurnedOn = "Inverter on",
    IGUI_SNT_PW_UseDryer = "Dryer",
    IGUI_SNT_PW_UseFreezer = "Freezer",
    IGUI_SNT_PW_UseFridge = "Fridge",
    IGUI_SNT_PW_UseLight = "Lights",
    IGUI_SNT_PW_UseMicro = "Microwave",
    IGUI_SNT_PW_UseOther = "Other",
    IGUI_SNT_PW_UseRadio = "Radio",
    IGUI_SNT_PW_UseStove = "Stove",
    IGUI_SNT_PW_UseTv = "TV",
    IGUI_SNT_PW_UseWasher = "Washer",
    IGUI_SNT_PW_Used = "used",
    IGUI_SNT_PW_UsingNow = "Using power now",
    IGUI_SNT_PW_Wind = "Wind turbine",
    IGUI_SNT_PW_WindDesc = "Gives power day and night when there is wind (about 0.3 kW, up to 1 kW in a storm). Two floors high: outdoors with nothing above it. Up to 4 for one inverter.",
    IGUI_SNT_PW_Winds = "Wind turbines",
    IGUI_SNT_PW_Windy = "windy",
}
local TR = TRS.cn
function getText(k, ...)
    local s = TR[k] or k
    local args = { ... }
    for i = 1, #args do
        s = s:gsub("%%" .. i, function() return tostring(args[i]) end)
    end
    return s
end
function getTimestampMs() return 1000 end
function getTexture() return {} end
local TOD = 13.8
function getGameTime() return { getTimeOfDay = function() return TOD end } end
Events = nil
local prints = {}
function print(s) prints[#prints + 1] = s end
local PLAYER = { getX = function() return 10 end, getY = function() return 10 end }
function getSpecificPlayer() return PLAYER end

-- ---- upstream stand-ins (SNT_Power.lua / SNT_PowerClient.lua helpers) --------
local flashes = {}
local hintsFail = false
local function T(k, ...) return getText(k, ...) end
local function clock(h)
    while h < 0 do h = h + 24 end
    h = h % 24
    local hh, mm = math.floor(h), math.floor((h - math.floor(h)) * 60 + 0.5)
    if mm >= 60 then hh, mm = (hh + 1) % 24, 0 end
    return string.format("%02d:%02d", hh, mm)
end
SNT = {
    text = function(k, ...) return getText(k, ...) end,
    mayOwner = function() return true end,
    Power = {
        LIMIT = { s = 12, w = 4, b = 2 }, BAT_MAX = 8, BAT_KWH = 1.0, GEN_R = 20, HIST_SLOTS = 48, LOW = 0.15,
        USE_NAME = { other = "IGUI_SNT_PW_UseOther", light = "IGUI_SNT_PW_UseLight", fridge = "IGUI_SNT_PW_UseFridge",
                     freezer = "IGUI_SNT_PW_UseFreezer", stove = "IGUI_SNT_PW_UseStove", micro = "IGUI_SNT_PW_UseMicro",
                     tv = "IGUI_SNT_PW_UseTv", radio = "IGUI_SNT_PW_UseRadio", washer = "IGUI_SNT_PW_UseWasher",
                     dryer = "IGUI_SNT_PW_UseDryer" },
    },
}
local PW = SNT.Power
function PW.nameOf(s) return s.nm or ("Power " .. tostring(s.nn or 1)) end
local UI = { list = {}, nowH = 100 }
SNT.PowerUI = UI
function UI.kw(v) return string.format("%.2f kW", tonumber(v) or 0) end
function UI.kwh(v) return string.format("%.1f", tonumber(v) or 0) end
function UI.clock(h) return clock(h) end
function UI.net(s) return (tonumber(s.prod) or 0) - (s.ac and (tonumber(s.use) or 0) or 0) end
function UI.pct(s)
    local cap = tonumber(s.cap) or 0
    if cap <= 0 then return 0 end
    return math.max(0, math.min(100, math.floor((tonumber(s.e) or 0) / cap * 100 + 0.5)))
end
function UI.sunText(sun) sun = tonumber(sun) or 0; if sun <= 0.02 then return T("IGUI_SNT_PW_Night") end; if sun < 0.45 then return T("IGUI_SNT_PW_Cloudy") end; return T("IGUI_SNT_PW_Sunny") end
function UI.windText(w) w = tonumber(w) or 0; if w < 0.05 then return T("IGUI_SNT_PW_Calm") end; if w < 0.6 then return T("IGUI_SNT_PW_Windy") end; return T("IGUI_SNT_PW_Storm") end
function UI.timeText(s)
    if (tonumber(s.cap) or 0) <= 0 then return T("IGUI_SNT_PW_NoBatteries") end
    return T("IGUI_SNT_PW_FullBy", clock(TOD + 3.2))
end
function UI.hints(s)
    if hintsFail then error("hints broken") end
    local out = {}
    if s.ng then out[#out + 1] = T("IGUI_SNT_PW_HintNoGrid") end
    if not s.on then out[#out + 1] = T("IGUI_SNT_PW_HintOff") end
    if (tonumber(s.cap) or 0) <= 0 then out[#out + 1] = T("IGUI_SNT_PW_HintNoBat") end
    if s.pin then out[#out + 1] = T("IGUI_SNT_PW_HintIndoor", s.pin) end
    if #out > 2 then out = { out[1], out[2] } end
    return out
end
function UI.flash(pts, k) flashes[#flashes + 1] = k end

ISPanel = {
    render = function() end,
    onMouseDown = function() return "panel" end,
}

local calls
local function newClass()
    calls = { pre = 0, render = 0, row = 0, down = 0, rename = 0 }
    SNTPowerPanel = {}
    function SNTPowerPanel.prerender(self) calls.pre = calls.pre + 1 end
    function SNTPowerPanel.render(self) calls.render = calls.render + 1 end
    function SNTPowerPanel.drawRow(list, y, item) calls.row = calls.row + 1; return y + 48 end
    function SNTPowerPanel.onMouseDown(self, x, y) calls.down = calls.down + 1; return "upstream" end
    function SNTPowerPanel.startRename(self) calls.rename = calls.rename + 1 end
    _G.MZTSentinelPowerPage = nil
    return dofile(PAGE_PATH)
end

-- ---- UI elements -------------------------------------------------------------
local function mkCtl(x, y, w, h, extra)
    local c = { x = x, y = y, width = w, height = h, visible = true }
    function c:getX() return self.x end
    function c:getY() return self.y end
    function c:getWidth() return self.width end
    function c:getHeight() return self.height end
    function c:setX(v) self.x = v end
    function c:setY(v) self.y = v end
    function c:setWidth(v) self.width = v end
    function c:setHeight(v) self.height = v end
    function c:setVisible(v) self.visible = v end
    function c:isVisible() return self.visible end
    function c:setEnable(v) self.enabled = v end
    c.rects = {}
    function c:drawText() end
    function c:drawRect(x, y, w, h, a, r, g, b) self.rects[#self.rects + 1] = { x = x, y = y, w = w, h = h, r = r, g = g, b = b } end
    function c:drawRectBorder() end
    function c:drawTextureScaled() end
    for k, v in pairs(extra or {}) do c[k] = v end
    return c
end

-- the panel as upstream builds it (createChildren with the creation size: 1040 x 650)
local function newPanel(w, h)
    local p = mkCtl(10, 70, 1040, 650)
    setmetatable(p, { __index = SNTPowerPanel })
    p.list = mkCtl(0, 0, 300, 650, { itemheight = 48, items = {}, selected = 1 })
    p.rx, p.rw = 316, 1040 - 316
    p.bOn = mkCtl(950, 0, 90, 26, { title = "ON" })
    p.bRange = mkCtl(316, 622, 150, 26, { title = T("IGUI_SNT_PW_ShowRange") })
    p.bRename = mkCtl(316, 0, 80, 26, { title = T("IGUI_SNT_PW_Rename") })
    p.entry = mkCtl(316, 0, 260, 26)
    p.entry.visible = false
    p.partRows = {}
    p.askAt = 0
    p:setWidth(w)
    p:setHeight(h)
    return p
end

-- ---- data --------------------------------------------------------------------
local LONG = { cn = "西北角废车场太阳能电力系统一号主逆变器", en = "North-west junkyard solar power system number one" }
local function system(kind)
    local s = { key = "1", x = 1500, y = 1500, z = 0, nm = TR == TRS.cn and "电力 1" or "Power 1", on = true, ac = true,
        e = 2.9, cap = 5.0, prod = 0.74, use = 0.30, ps = 4, pw = 4, pb = 1, sun = 0.46, wind = 0.4, kph = 40,
        sk = 0.084, wk = 0.15, mk = 3.4, us = 2.1, dawn = 6, pts = { { 1, 1, 0, "s" } },
        cb = { { 0.59, 0.59, 0.59, 0.59, 0.59 } },
        dv = { { t = "freezer", n = 2, kw = 0.16 }, { t = "light", n = 37, kw = 0.07 }, { t = "other", n = 1, kw = 0.05 } },
        h = {} }
    for i = 1, 48 do
        local slot = 200 - 48 + i
        local sun = (i > 10 and i < 30) and 1.4 or 0.02
        s.h[i] = { slot, 59, sun, 0.3 }
    end
    s.h[20][3], s.h[21][3] = 0, 1.5               -- a steep part
    if kind == "full" then
        s.ld = nil
        s.pin = 2
        s.ng = true
        s.nm = LONG[TR == TRS.cn and "cn" or "en"]
        s.cb[2] = { 1, 0.1, 0.5, 0.05, 1, 1, 1, 0.99 }
        for _, t in ipairs({ "fridge", "stove", "micro", "tv", "radio", "washer", "dryer" }) do
            s.dv[#s.dv + 1] = { t = t, n = 3, kw = 0.33 }
        end
    elseif kind == "bare" then
        s.ld = true
        s.cb, s.cap, s.e, s.dv, s.h, s.on = {}, 0, 0, {}, {}, false
    elseif kind == "drain" then
        s.ld = true
        s.prod, s.use, s.sun = 0, 1.2, 0
    end
    return s
end

-- ---- checks ------------------------------------------------------------------
local function rectOf(c) return { x = c.x, y = c.y, w = c.width, h = c.height } end
local function overlap(a, b)
    return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end
local function inside(a, b)
    return a.x >= b.x - 0.001 and a.y >= b.y - 0.001 and a.x + a.w <= b.x + b.w + 0.001 and a.y + a.h <= b.y + b.h + 0.001
end

local texts
local function hook(s, x, y, font, box)
    texts[#texts + 1] = { s = s, x = x, y = y, w = textW(font, s), h = fh(font), box = box }
end

local function checkTexts(where, panelRect, controls)
    for i, t in ipairs(texts) do
        assertTrue(t.box ~= nil, where .. ": text without a box: " .. t.s)
        assertTrue(inside(t, t.box), where .. ": text out of its box " .. tostring(t.box.name) .. ": '" .. t.s .. "' x=" .. t.x
            .. " w=" .. t.w .. " y=" .. t.y .. " box=" .. t.box.x .. "," .. t.box.y .. "," .. t.box.w .. "," .. t.box.h)
        assertTrue(inside(t, panelRect), where .. ": text out of the panel: '" .. t.s .. "'")
        for j = i + 1, #texts do
            local u = texts[j]
            assertTrue(not overlap(t, u), where .. ": texts overlap: '" .. t.s .. "' (" .. t.x .. "," .. t.y .. ") and '" .. u.s
                .. "' (" .. u.x .. "," .. u.y .. ")")
        end
        for name, c in pairs(controls) do
            if c.visible then
                assertTrue(not overlap(t, rectOf(c)), where .. ": text on the " .. name .. " button: '" .. t.s .. "'")
            end
        end
    end
end

local FONTS = { { 14, 20, 24 }, { 16, 23, 30 }, { 26, 32, 40 }, { 38, 45, 55 } }
-- 1040 x 1000 / 1040 x 1655: the window keeps its creation width as minimum, so tall and narrow pages happen too
local SIZES = { { 1040, 650 }, { 1040, 583 }, { 1040, 1000 }, { 1040, 1655 }, { 1480, 950 }, { 1880, 1000 }, { 2497, 1655 }, { 2497, 1700 } }
local LANGS = { { "cn", 1.0 }, { "en", 0.6 }, { "en", 1.0 } }

local M = newClass()
assertTrue(SNTPowerPanel._mztPowerPageApplied, "patch applied")
M.onText = hook
local cases, drawnLower, skippedUpper = 0, 0, 0
for _, lg in ipairs(LANGS) do
    TR, ASCII_F = TRS[lg[1]], lg[2]
    for _, f in ipairs(FONTS) do
        fS, fM, fL = f[1], f[2], f[3]
        for _, sz in ipairs(SIZES) do
            for _, kind in ipairs({ "full", "plain", "bare", "drain", "none", "edit" }) do
                local w, h = sz[1], sz[2]
                local where = lg[1] .. "/" .. lg[2] .. " font " .. fS .. " " .. w .. "x" .. h .. " " .. kind
                local p = newPanel(w, h)
                local s = (kind ~= "none") and system(kind) or nil
                UI.list = s and { s } or {}
                p.sel = s
                if kind == "edit" then p.entry.visible = true end
                p.list.items = { { item = s or system("plain"), index = 1, height = 48 } }
                p:prerender()
                local m, L = p.mztM, p.mztL
                assertTrue(L ~= nil, where .. ": layout")
                -- children follow the live size
                assertEq(p.list.width, L.listW, where .. ": list width")
                assertEq(p.list.height, h, where .. ": list height")
                assertEq(p.list.itemheight, m.rowH, where .. ": row height")
                assertEq(p.list.items[1].height, m.rowH, where .. ": existing row height")
                assertEq(p.rx, L.listW + 16, where .. ": rx")
                assertEq(p.rw, w - p.rx, where .. ": rw")
                assertEq(p.bOn.x + p.bOn.width, w, where .. ": ON at the right edge")
                assertEq(p.bRange.y + p.bRange.height, h, where .. ": Show range at the bottom")
                assertTrue(p.bOn.height >= fS + 8 and p.bRange.height >= fS + 8, where .. ": button height from the font")
                assertTrue(p.bRange.width >= textW("Small", p.bRange.title), where .. ": Show range text fits")
                texts = {}
                p:render()
                assertEq(calls.render, 0, where .. ": upstream render not used")
                local panelRect = { x = L.rx, y = 0, w = L.rw, h = h }
                local controls = { on = p.bOn, range = p.bRange, rename = p.bRename }
                if kind == "edit" then controls.entry = p.entry end
                checkTexts(where, panelRect, controls)
                -- the boxes end above the buttons
                local boxes = {}
                for _, t in ipairs(texts) do
                    local b = t.box
                    if b.name == "parts" or b.name == "batteries" or b.name == "use" or b.name == "graph" then
                        boxes[b.name] = b
                        assertTrue(b.y + b.h <= L.bottom, where .. ": box " .. b.name .. " ends below the page")
                    end
                end
                if s then
                    if boxes.parts then
                        assertTrue(boxes.batteries ~= nil, where .. ": both upper boxes")
                        if boxes.use then
                            drawnLower = drawnLower + 1
                            assertTrue(boxes.graph ~= nil, where .. ": both lower boxes")
                            assertTrue(boxes.use.y >= boxes.parts.y + boxes.parts.h, where .. ": lower row under the upper row")
                        end
                    else
                        skippedUpper = skippedUpper + 1
                    end
                    -- the header button does not cover the name or the state
                    if p.bRename.visible then
                        assertTrue(p.bRename.x >= L.rx and p.bRename.x + p.bRename.width <= p.bOn.x, where .. ": rename button between name and ON")
                    end
                    -- every drawn part row can be clicked
                    for _, r in ipairs(p.partRows) do
                        assertTrue(r.h >= fS, where .. ": part row height")
                    end
                end
                -- list row
                texts = {}
                local y2 = SNTPowerPanel.drawRow(p.list, 0, p.list.items[1])
                assertEq(y2, m.rowH, where .. ": row returns its height")
                checkTexts(where .. " row", { x = 0, y = 0, w = p.list.width, h = m.rowH }, {})
                if BUDGET and kind == "full" and lg[2] == 1.0 and lg[1] == "cn" then
                    local pb, ub = boxes.parts, boxes.use
                    io.write(string.format("%s: list %d row %d ctl %d hdr %d card %d | upper y %s h %s | lower h %s | bottom %d\n",
                        where, L.listW, m.rowH, m.ctlH, m.hdrH, m.cardH, pb and pb.y or "-", pb and pb.h or "-", ub and ub.h or "-", L.bottom))
                end
                cases = cases + 1
            end
        end
    end
end
assertTrue(drawnLower > 0, "the lower boxes are drawn in some cases")
assertTrue(skippedUpper > 0, "short pages leave the boxes out (38 px font in the creation size)")

-- big font in the window size the frame gives it by default (1060 x 780 x 38/16 = 2517 x 1852): everything is drawn
TR, ASCII_F = TRS.cn, 1.0
fS, fM, fL = 38, 45, 55
do
    local p = newPanel(2497, 1655)
    local s = system("full")
    UI.list = { s }
    p.sel = s
    p:prerender()
    texts = {}
    p:render()
    local seen = {}
    for _, t in ipairs(texts) do seen[t.box.name] = true end
    for _, n in ipairs({ "header", "hints", "tile", "sum", "bar", "parts", "batteries", "use", "graph", "footer" }) do
        assertTrue(seen[n], "38 px default window: " .. n .. " drawn")
    end
    -- the today values and the 24 h graph labels are there
    local found = {}
    for _, t in ipairs(texts) do found[t.s] = true end
    assertTrue(found["3.4 kWh"] and found["2.1 kWh"] and found["1.3 kWh"], "today values")
    assertTrue(found[T("IGUI_SNT_PW_Now")], "graph: now label")
    assertTrue(found["100%"] and found["0%"] and found["kW"], "graph: scales")
    assertTrue(found["59%"], "battery cells show their charge")

    -- steep part of the graph: the yellow (made) line is continuous
    local sun = {}
    for _, r in ipairs(p.rects) do
        if r.w == 2 and r.r == 1.0 and r.g == 0.82 and r.b == 0.25 then sun[#sun + 1] = r end
    end
    assertTrue(#sun > 20, "made line drawn")
    local gaps = 0
    for i = 2, #sun do
        local a, b = sun[i - 1], sun[i]
        if b.x - a.x <= 2.01 and b.x >= a.x then
            if b.y > a.y + a.h + 0.01 or a.y > b.y + b.h + 0.01 then gaps = gaps + 1 end
        end
    end
    assertEq(gaps, 0, "no vertical gaps in the made line")

    -- clicks: double-click on the name renames, a part row lights the parts, elsewhere goes to the panel
    local L = p.mztL
    calls.rename = 0
    local t0 = 1000
    getTimestampMs = function() return t0 end
    p:onMouseDown(L.rx + 5, math.floor(L.hdrH / 2))
    t0 = 1200
    p:onMouseDown(L.rx + 5, math.floor(L.hdrH / 2))
    assertEq(calls.rename, 1, "double-click on the name renames")
    local r = p.partRows[2]
    flashes = {}
    p:onMouseDown(r.x + 10, r.y + math.floor(r.h / 2))
    assertEq(flashes[1], "w", "part row click lights the wind turbines")
    assertEq(p:onMouseDown(L.rx + 5, 2000), "panel", "other clicks go to ISPanel")
    assertEq(calls.down, 0, "upstream click handler not used")
    getTimestampMs = function() return 1000 end

    -- stable over frames; recalculated on resize and font change
    local L1 = p.mztL
    p:prerender()
    assertTrue(p.mztL == L1, "same layout object on an unchanged frame")
    p:setWidth(2000)
    p:prerender()
    assertTrue(p.mztL ~= L1 and p.rw == 2000 - p.rx and p.bOn.x + p.bOn.width == 2000, "resize recalculates")
    local L2 = p.mztL
    fS, fM, fL = 26, 32, 40
    p:prerender()
    assertTrue(p.mztL ~= L2 and p.list.itemheight == p.mztM.rowH, "font change recalculates")
end

-- texts are cut on whole UTF-8 characters
fS = 16
do
    local cut = M.fit("Small", "西北角废车场太阳能", 16 * 4)
    assertEq(cut, "西...", "cut keeps whole characters")
    assertEq(M.fit("Small", "abc", 0), "", "no room, no text")
    local two = M.wrap2("Small", "日照 46% - 风速 40 km/h", 16 * 6)
    assertTrue(#two <= 2, "at most two lines")
end

-- fallback: a drawing error goes back to upstream for good and is logged once
do
    local p = newPanel(1480, 950)
    TR, ASCII_F = TRS.cn, 1.0
    local s = system("plain")
    UI.list = { s }
    p.sel = s
    p:prerender()
    prints = {}
    calls.render = 0
    hintsFail = true
    p:render()
    p:render()
    hintsFail = false
    p:render()
    assertEq(calls.render, 3, "upstream render after a drawing error")
    local n = 0
    for _, l in ipairs(prints) do if l:find("Power page drawing fix disabled", 1, true) then n = n + 1 end end
    assertEq(n, 1, "drawing error logged once")
    -- after the drawing fell back, the buttons stay where they are (upstream draws its footer at fixed pixels)
    local onX = p.bOn.x
    p:setWidth(1700)
    p:prerender()
    assertEq(p.bOn.x, onX, "buttons not moved after the drawing fallback")
    assertEq(p.rw, 1700 - p.rx, "list and detail width still follow")
end

-- list row error: upstream row from then on, logged once
do
    local M2 = newClass()
    local p = newPanel(1480, 950)
    local s = system("plain")
    UI.list = { s }
    p.sel = s
    p:prerender()
    prints = {}
    local keepName = PW.nameOf
    PW.nameOf = function() error("name broken") end
    local item = { item = s, index = 1 }
    assertEq(SNTPowerPanel.drawRow(p.list, 0, item), 48, "upstream row after a row error")
    PW.nameOf = keepName
    assertEq(SNTPowerPanel.drawRow(p.list, 0, item), 48, "stays upstream")
    assertEq(calls.row, 2, "upstream row used twice")
    local n = 0
    for _, l in ipairs(prints) do if l:find("Power page list row fix disabled", 1, true) then n = n + 1 end end
    assertEq(n, 1, "row error logged once")
end

-- layout error: upstream prerender, render and click from then on, logged once
do
    local M3 = newClass()
    local p = newPanel(1480, 950)
    local s = system("plain")
    UI.list = { s }
    p.sel = s
    prints = {}
    local keepTM = getTextManager
    getTextManager = function() error("no text manager") end
    p:prerender()
    getTextManager = keepTM
    p:prerender()
    p:render()
    p:onMouseDown(400, 10)
    assertEq(calls.pre, 2, "upstream prerender still runs")
    assertEq(calls.render, 1, "upstream render after a layout error")
    assertEq(calls.down, 1, "upstream click after a layout error")
    assertTrue(p.mztL == nil, "no layout kept")
    local n = 0
    for _, l in ipairs(prints) do if l:find("Power page layout fix disabled", 1, true) then n = n + 1 end end
    assertEq(n, 1, "layout error logged once")
end

-- install is idempotent; a missing upstream class does nothing
do
    local before = SNTPowerPanel.render
    M.install()
    M.install()
    assertTrue(SNTPowerPanel.render == before, "install twice changes nothing")
    local keep = SNTPowerPanel
    SNTPowerPanel = nil
    _G.MZTSentinelPowerPage = nil
    dofile(PAGE_PATH)
    SNTPowerPanel = keep
    -- server: nothing loads
    local srv = isServer
    isServer = function() return true end
    _G.MZTSentinelPowerPage = nil
    assertEq(dofile(PAGE_PATH), nil, "server does not load the page")
    isServer = srv
end

_G.next = origNext
io.write("SENTINEL_POWER_PAGE_TEST_OK cases=" .. cases .. "\n")
