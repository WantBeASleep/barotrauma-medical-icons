---@type LoggerLevels
local level = ...

---Writes an informational message when the logger level allows it.
---@param self Logger
---@param message string
---@return nil
return function(self, message)
    ---@diagnostic disable-next-line: invisible
    if self.level > level.info then
        return
    end

    self:log(message, level.info, Color.Cyan)
end
