--[[
ProjectCookMicrowaveFix - merged into MyZombieTweaks.

Project Cook 1.4.15 routes its cooker ON button through ISToggleStoveAction.
That action's vanilla isValid() only checks getObjectIndex(), which can be -1
for a world-item or counter-child microwave even though the object still has a
valid square. The action is then cancelled and the microwave never toggles.

This client-side compatibility shim relaxes only that validity check for an
object with a real square, then falls back to the original check. It does not
modify item data or server files.

The vanilla ISMicrowaveUI OK button already sends the server-side
setOvenParamsAndToggle command, including timer and temperature, so it is
intentionally left untouched here.
]]--

if not isClient() then
    return
end

local function apply()
    local okAction = pcall(require, "TimedActions/ISToggleStoveAction")
    if not okAction or not ISToggleStoveAction or ISToggleStoveAction._mztPatched then
        return
    end

    local originalIsValid = ISToggleStoveAction.isValid
    if type(originalIsValid) ~= "function" then
        return
    end

    function ISToggleStoveAction:isValid()
        if self.object and self.object.getSquare then
            local ok, square = pcall(self.object.getSquare, self.object)
            if ok and square then
                return true
            end
        end
        return originalIsValid(self)
    end

    ISToggleStoveAction._mztPatched = true
    print("[MyZombieTweaks:Microwave] Project Cook toggle compatibility active (0.2.6)")
end

Events.OnGameStart.Add(apply)