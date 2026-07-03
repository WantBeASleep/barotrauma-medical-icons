---@diagnostic disable: invisible
---Creates a logger copy with one more prefix segment.
---@param self Logger
---@param prefix string
---@return Logger
return function(self, prefix)
    local child = {
        prefix = {},
        level = self.level,
        console = self.console,
        levels = self.levels,
    }

    for index, value in ipairs(self.prefix) do
        child.prefix[index] = value
    end

    table.insert(child.prefix, prefix)

    return setmetatable(child, { __index = self })
end
