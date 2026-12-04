--[[
VHSQueueCN - Simplified Chinese UI text for VHS Queue (VHSQueue 0.9.2).

VHS Queue hardcodes its English strings in Lua instead of using getText keys,
so a normal Translate/CN JSON pack cannot cover it. This client-only file
translates only VHS Queue's context-menu labels and modal dialogs, using exact
string / line-prefix matching. It does not touch VHS Queue's Lua, items, data
or networking.

Load order: TimeScaleCompensation is after VHSQueue in the Mods list, so these
wrappers are installed after VHS Queue has created its UI.
]]--

if not isClient() then
    return
end

local fullText = {
    ["This is not a Premium Technologies Television.\n\nThe programme requires a Premium Technologies Television."] =
        "这不是 Premium Technologies 电视机。\n\n本程序需要一台 Premium Technologies 电视机。",
    ["All installation requirements are present.\n\nChoose Install VHS Batch Play Programme to configure this TV."] =
        "所有安装条件均已满足。\n\n选择“安装 VHS 批量播放程序”来配置这台电视。",
}

local exact = {
    -- Context menu
    ["VHS Batch: Check Installation Requirements"] = "VHS 批量播放：检查安装条件",
    ["Install VHS Batch Play Programme"] = "安装 VHS 批量播放程序",
    ["VHS Batch: Start Playback"] = "VHS 批量播放：开始播放",
    ["VHS Batch: Stop Playback"] = "VHS 批量播放：停止播放",
    ["VHS Batch: Retrieve Tape"] = "VHS 批量播放：取回录像带",
    ["VHS Batch: Reconnect Hardware"] = "VHS 批量播放：重新连接硬件",
    ["VHS Batch: Diagnostics"] = "VHS 批量播放：诊断",
    ["VHS Batch: MASTER RESET (Reinstall)"] = "VHS 批量播放：主重置（重新安装）",

    -- Modal titles and short messages
    ["VHS Batch Play Programme"] = "VHS 批量播放程序",
    ["VHS-BATCH Diagnostics"] = "VHS 批量播放诊断",
    ["Installation requirements missing:"] = "安装条件不足：",
    ["Electrical level 1"] = "电工等级 1",
    ["storage on the TV tile"] = "电视同一格内的存储容器",
    ["nearby Desktop Computer"] = "附近的台式电脑",
    ["Cannot install programme. The required storage or Desktop Computer could not be read."] =
        "无法安装程序：无法读取所需的存储容器或台式电脑。",
    ["Cannot install programme. The station hardware coordinates could not be read."] =
        "无法安装程序：无法读取站点硬件坐标。",
    ["Cannot install programme. The TV location could not be read."] =
        "无法安装程序：无法读取电视位置。",
    ["VHS Batch found no unwatched tapes for this character."] =
        "VHS 批量播放没有找到该角色未观看的录像带。",
    ["VHS Batch found no VHS tapes in the storage container."] =
        "VHS 批量播放在存储容器中没有找到录像带。",
    ["VHS Batch complete."] = "VHS 批量播放完成。",
    ["VHS Batch complete. All tapes were watched or skipped."] =
        "VHS 批量播放完成：所有录像带均已观看或跳过。",
    ["Hardware reconnected. The replacement PC and storage are now linked."] =
        "硬件已重新连接：替换的电脑和存储容器已建立连接。",
    ["Reconnection failed: the replacement hardware is not valid for this station."] =
        "重新连接失败：替换硬件不适用于该站点。",
    ["Replacement hardware coordinates could not be read."] =
        "无法读取替换硬件的坐标。",
    ["Replacement hardware must include a nearby Desktop Computer and storage on the TV tile."] =
        "替换硬件必须包含附近的台式电脑，以及电视同一格内的存储容器。",
    ["Ejected VHS tape."] = "已弹出录像带。",
    ["Ejected stranded VHS tape during reconnect."] = "重新连接时弹出了卡住的录像带。",
    ["Inserted VHS tape."] = "已插入录像带。",
    ["MASTER RESET complete. Install VHSQueue again."] =
        "主重置完成。请重新安装 VHS 批量播放程序。",
    ["MASTER RESET request sent. The station will return to factory state..."] =
        "已发送主重置请求。站点将恢复到出厂状态……",
    ["Installation request sent to the VHSQ server..."] =
        "已向 VHSQ 服务器发送安装请求……",
    ["Hardware reconnect request sent to the VHSQ server..."] =
        "已向 VHSQ 服务器发送硬件重连请求……",
    ["The VHSQ server rejected the installation request."] =
        "VHSQ 服务器拒绝了安装请求。",
    ["VHS Batch Play Programme installed. The TV is now a VHS station."] =
        "VHS 批量播放程序已安装。这台电视现在是一个 VHS 站点。",
    ["The computer must be within three tiles of the television."] =
        "电脑必须在电视机三格范围内。",
    ["The VHS container must occupy the same tile as the television."] =
        "VHS 容器必须和电视机在同一格。",
    ["Maximum cable/network distance is three tiles."] =
        "线缆/网络的最大距离为三格。",
    ["Run the installation programme to continue."] = "运行安装程序以继续。",
    ["This Premium Technologies Television is not configured."] =
        "这台 Premium Technologies 电视机尚未配置。",
    ["A tape remains stuck in the VCR. Use MASTER RESET to force-eject it."] =
        "录像机内仍有卡住的录像带。请使用主重置强制弹出。",
    ["TV is turned off."] = "电视已关闭。",
    ["TV station no longer exists."] = "电视站点已不存在。",
    ["TV/VCR no longer exists."] = "电视/录像机已不存在。",
    ["TV station location could not be read."] = "无法读取电视站点位置。",
    ["TV/VCR already contains another tape."] = "电视/录像机中已有另一盘录像带。",
    ["CURRENT PROGRAMME ........ "] = "当前节目 ........ ",
    ["UNWATCHED TAPES .......... "] = "未观看录像带 .......... ",
    ["TV/VCR LINK .............. ONLINE"] = "电视/录像机连接 ........ 在线",
    ["COMPUTER LINK ............ ONLINE"] = "电脑连接 .............. 在线",
    ["PROGRAMME MEMORY ......... OK"] = "程序内存 .............. 正常",
    ["OPERATOR ACTION: Correct the fault, then select RECONNECT."] =
        "操作员操作：排除故障后选择“重新连接”。",
    ["OPERATOR ACTION: Move the computer closer and select RECONNECT."] =
        "操作员操作：将电脑移近后选择“重新连接”。",
    ["OPERATOR ACTION: Restore the computer link and select RECONNECT."] =
        "操作员操作：恢复电脑连接后选择“重新连接”。",
    ["OPERATOR ACTION: Restore the container and select RECONNECT."] =
        "操作员操作：恢复存储容器后选择“重新连接”。",
    ["PLEASE DO NOT ADJUST THE EQUIPMENT."] = "请勿调整设备。",
    ["READY FOR UNWATCHED MEDIA."] = "已准备好播放未观看的媒体。",
    ["SELECT START TO BEGIN AUTOMATED PLAYBACK."] = "选择“开始”以启动自动播放。",
}

local prefixes = {
    ["VHS Batch: "] = "VHS 批量播放：",
    ["VHS-BATCH "] = "VHS 批量播放 ",
    ["VHS Batch paused: "] = "VHS 批量播放已暂停：",
    ["Cannot install programme. Missing: "] = "无法安装程序。缺少：",
    ["UNWATCHED TAPES .......... "] = "未观看录像带 .......... ",
    ["CURRENT PROGRAMME ........ "] = "当前节目 ........ ",
    ["VHS-BATCH PLAY PROGRAMME v"] = "VHS 批量播放程序 v",
    ["ADVANCED HOME VIDEO MANAGEMENT SYSTEM"] = "高级家庭录像管理系统",
    ["COPYRIGHT 1993 VHSQ SYSTEMS"] = "版权所有 1993 VHSQ SYSTEMS",
    ["SYSTEM STATUS: NOT INSTALLED"] = "系统状态：未安装",
    ["SYSTEM STATUS: PAUSED"] = "系统状态：已暂停",
    ["SYSTEM STATUS: PLAYBACK IN PROGRESS"] = "系统状态：正在播放",
    ["SYSTEM STATUS: QUEUE READY"] = "系统状态：队列就绪",
    ["SYSTEM STATUS: STANDBY"] = "系统状态：待机",
    ["FAULT 04: VHS STORAGE LINK LOST"] = "故障 04：VHS 存储连接丢失",
    ["FAULT 07: DESKTOP COMPUTER LINK LOST"] = "故障 07：台式电脑连接丢失",
    ["FAULT 08: COMPUTER LINK OUT OF RANGE"] = "故障 08：电脑连接超出范围",
    ["FAULT 99: OPERATOR INTERVENTION REQUIRED"] = "故障 99：需要操作员干预",
    ["The VHS container must occupy the same tile as the television."] =
        "VHS 容器必须和电视机在同一格。",
    ["The computer must be within three tiles of the television."] =
        "电脑必须在电视机三格范围内。",
    ["Maximum cable/network distance is three tiles."] =
        "线缆/网络的最大距离为三格。",
    ["Run the installation programme to continue."] = "运行安装程序以继续。",
}

local function translateLine(line)
    local value = exact[line]
    if value then
        return value
    end
    for prefix, replacement in pairs(prefixes) do
        if line:sub(1, #prefix) == prefix then
            return replacement .. line:sub(#prefix + 1)
        end
    end
    return line
end

local function translate(value)
    if type(value) ~= "string" then
        return value
    end
    local whole = fullText[value]
    if whole then
        return whole
    end
    local lines = {}
    for line in (value .. "\n"):gmatch("(.-)\n") do
        lines[#lines + 1] = translateLine(line)
    end
    return table.concat(lines, "\n")
end

-- VHS Queue builds every world-menu label through ISContextMenu:addOption and
-- optionally allocOption (addOptionOnTop / insertOptionAfter). Other Chinese
-- packs also wrap these methods, and PZ loads UI classes in its own order, so
-- install the wrappers again on OnGameStart and cover both entry points.
local hookedAddOption
local hookedAllocOption

local function patchContextMenu()
    if not (ISContextMenu and ISContextMenu.addOption and ISContextMenu.allocOption) then
        return false
    end

    if ISContextMenu.addOption ~= hookedAddOption then
        local originalAddOption = ISContextMenu.addOption
        hookedAddOption = function(self, name, target, onSelect, ...)
            return originalAddOption(self, translate(name), target, onSelect, ...)
        end
        ISContextMenu.addOption = hookedAddOption
    end

    if ISContextMenu.allocOption ~= hookedAllocOption then
        local originalAllocOption = ISContextMenu.allocOption
        hookedAllocOption = function(self, name, ...)
            return originalAllocOption(self, translate(name), ...)
        end
        ISContextMenu.allocOption = hookedAllocOption
    end

    return true
end

if patchContextMenu() then
    print("[VHSQueueCN] context-menu hook installed at load")
else
    print("[VHSQueueCN] ISContextMenu not ready at load; retrying on game start")
end

if Events and Events.OnGameStart then
    Events.OnGameStart.Add(function()
        if patchContextMenu() then
            print("[VHSQueueCN] context-menu hook active")
        else
            print("[VHSQueueCN] WARNING: ISContextMenu unavailable")
        end
    end)
end

-- VHS Queue's showScreen() creates an ISModalDialog, then sets .title after
-- new(); initialise() runs afterwards, so translate both fields there.
if ISModalDialog and ISModalDialog.initialise then
    local originalInitialise = ISModalDialog.initialise
    function ISModalDialog:initialise()
        self.title = translate(self.title)
        self.text = translate(self.text)
        return originalInitialise(self)
    end
end

--[[
Some saves contain VHS tapes whose media index was lost and whose baked-in
display name is mojibake, e.g. "VHS y>;n". These appear as disabled world-item
entries in the context menu. Repair the display name from the media data (or a
readable fallback) whenever the item is shown, and update the menu labels built
before this handler ran.
]]--

local function mediaDisplayName(item)
    local ok, md = pcall(function() return item:getMediaData() end)
    if not ok or not md then return nil end
    local ok2, name = pcall(function() return md:getTranslatedItemDisplayName() end)
    if ok2 and type(name) == "string" and name ~= "" and name ~= "nil" then
        return name
    end
    return nil
end

local function isVHSTape(item)
    if not item or not item.getFullType then return false end
    local ft = item:getFullType()
    if ft == "Base.VHS_Home" or ft == "Base.VHS_Retail" then return true end
    local name = item.getName and item:getName() or ""
    return type(name) == "string" and name:sub(1, 4) == "VHS "
end

local function fixVHSItem(item)
    if not isVHSTape(item) then return nil end
    local old = item:getName()
    local nice = mediaDisplayName(item)
    if not nice then
        nice = "VHS 录像带（标题丢失）"
    end
    if nice ~= old then
        print("[VHSQueueCN] VHS item: " .. tostring(old) .. " -> " .. tostring(nice))
        item:setName(nice)
        return old, nice
    end
    return old, nice
end

local function fixContainer(container, renamed)
    if not container or not container.getItems then return end
    local ok, items = pcall(function() return container:getItems() end)
    if not ok or not items then return end
    for i = 0, items:size() - 1 do
        local old, nice = fixVHSItem(items:get(i))
        if old and nice and old ~= nice then renamed[old] = nice end
    end
end

local function rewriteOptions(context, renamed)
    if not context or not context.options then return end
    for i = 1, #context.options do
        local opt = context.options[i]
        if opt and opt.name then
            if renamed[opt.name] then
                opt.name = renamed[opt.name]
            elseif renamed["拿起 " .. opt.name] then
                opt.name = "拿起 " .. renamed["拿起 " .. opt.name]
            end
            if opt.target and opt.target.getItem then
                local ok, item = pcall(function() return opt.target:getItem() end)
                if ok and item then
                    local old, nice = fixVHSItem(item)
                    if old and nice and old ~= nice then opt.name = nice end
                end
            end
        end
    end
end

if Events and Events.OnFillWorldObjectContextMenu then
    Events.OnFillWorldObjectContextMenu.Add(function(playerNum, context, worldobjects, test)
        local renamed = {}
        for _, obj in ipairs(worldobjects or {}) do
            local ok, isWorldItem = pcall(function() return instanceof(obj, "IsoWorldInventoryObject") end)
            if ok and isWorldItem then
                local ok2, item = pcall(function() return obj:getItem() end)
                if ok2 and item then
                    local old, nice = fixVHSItem(item)
                    if old and nice and old ~= nice then renamed[old] = nice end
                end
            end
            if obj and obj.getContainer then
                local ok3, container = pcall(function() return obj:getContainer() end)
                if ok3 and container then fixContainer(container, renamed) end
            end
        end
        rewriteOptions(context, renamed)
    end)
end

if Events and Events.OnFillInventoryObjectContextMenu then
    Events.OnFillInventoryObjectContextMenu.Add(function(playerNum, context, items)
        local renamed = {}
        for _, entry in ipairs(items or {}) do
            local item = entry
            if type(entry) == "table" and entry.items then item = entry.items[1] end
            local old, nice = fixVHSItem(item)
            if old and nice and old ~= nice then renamed[old] = nice end
        end
        rewriteOptions(context, renamed)
    end)
end
