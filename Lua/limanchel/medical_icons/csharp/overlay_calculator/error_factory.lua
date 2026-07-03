---@alias OverlayCalculatorWrapperErrorCode
---| '"unknown"'

---@class OverlayCalculatorError
---@field operation OverlayCalculatorOperation
---@field code OverlayCalculatorErrorCode|OverlayCalculatorWrapperErrorCode|string
---@field message string|nil
---@field cause any

---@class OverlayCalculatorErrorFactory
---@field new fun(operation: OverlayCalculatorOperation, cause: any): OverlayCalculatorError

---@type OverlayCalculatorErrorFactory
local error_factory = {}

local UNKNOWN_ERROR_CODE = "unknown"
local ERROR_CAUSE_CODE_FIELD = "Code"
local ERROR_CAUSE_MESSAGE_FIELD = "Message"

---Reads a field from a LuaCs/C# error object without letting field access throw.
---@param cause any
---@param field_name string
---@return string|nil
local function read_cause_field(cause, field_name)
    if cause == nil then
        return nil
    end

    local ok, result = pcall(function()
        return cause[field_name]
    end)

    if not ok or result == nil then
        return nil
    end

    return tostring(result)
end

---Returns a stable error code, preferring the C# exception Code field when present.
---@param cause any
---@return OverlayCalculatorErrorCode|OverlayCalculatorWrapperErrorCode|string
local function get_code(cause)
    local code = read_cause_field(cause, ERROR_CAUSE_CODE_FIELD)
    if code ~= nil and code ~= "" then
        return code
    end

    return UNKNOWN_ERROR_CODE
end

---Returns a human-readable error message, preferring the C# exception Message field when present.
---@param cause any
---@return string|nil
local function get_message(cause)
    local message = read_cause_field(cause, ERROR_CAUSE_MESSAGE_FIELD)
    if message ~= nil and message ~= "" then
        return message
    end
end

---Normalizes any Lua/LuaCs/C# failure into the overlay calculator error shape.
---@param operation OverlayCalculatorOperation
---@param cause any
---@return OverlayCalculatorError
function error_factory.new(operation, cause)
    return {
        operation = operation,
        code = get_code(cause),
        message = get_message(cause),
        cause = cause,
    }
end

return error_factory
