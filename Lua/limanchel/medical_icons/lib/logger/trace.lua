---@type LoggerLevels
local level = ...

---Writes a trace message when the logger level allows it.
---@param self Logger
---@param message string
---@return nil
return function(self, message)
    ---@diagnostic disable-next-line: invisible
    if self.level > level.trace then
        return
    end

    self:log(message, level.trace, Color.Gray)
end
