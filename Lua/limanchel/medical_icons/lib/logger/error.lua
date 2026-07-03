---@type LoggerLevels
local level = ...

---Writes an error message when the logger level allows it.
---@param self Logger
---@param message string
---@return nil
return function(self, message)
    ---@diagnostic disable-next-line: invisible
    if self.level > level.error then
        return
    end

    self:log(message, level.error, Color.Red)
end
