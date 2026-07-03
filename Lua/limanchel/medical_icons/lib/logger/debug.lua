---@type LoggerLevels
local level = ...

---Writes a debug message when the logger level allows it.
---@param self Logger
---@param message string
---@return nil
return function(self, message)
    ---@diagnostic disable-next-line: invisible
    if self.level > level.debug then
        return
    end

    self:log(message, level.debug, Color.Green)
end
