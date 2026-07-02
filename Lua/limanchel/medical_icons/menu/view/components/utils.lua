---@class MenuComponentUtils
---@field open_url fun(url: string): boolean
---@field clamp fun(value: number, min_value: number, max_value: number): number
---@field round fun(value: number): integer
---@field snap fun(value: number, step: number): number
---@field format_number fun(value: number, decimals: integer): string

---@type MenuComponentUtils
local utils = {}

local game_main = LuaUserData.CreateStatic("Barotrauma.GameMain")

---@param url string
---@return boolean
function utils.open_url(url)
    local ok = pcall(function()
        game_main.ShowOpenUriPrompt(url, nil, nil)
    end)
    return ok
end

---@param value number
---@param min_value number
---@param max_value number
---@return number
function utils.clamp(value, min_value, max_value)
    if value < min_value then
        return min_value
    end
    if value > max_value then
        return max_value
    end
    return value
end

---@param value number
---@return integer
function utils.round(value)
    return math.floor(value + 0.5)
end

---@param value number
---@param step number
---@return number
function utils.snap(value, step)
    return math.floor(value / step + 0.5) * step
end

---@param value number
---@param decimals integer
---@return string
function utils.format_number(value, decimals)
    if decimals <= 0 then
        return tostring(utils.round(value))
    end
    return string.format("%." .. tostring(decimals) .. "f", value)
end

return utils
