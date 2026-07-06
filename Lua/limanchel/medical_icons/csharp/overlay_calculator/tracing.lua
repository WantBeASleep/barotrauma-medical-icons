---@class OverlayCalculatorTracing
---@field call fun(operation: OverlayCalculatorOperation, details: string|nil)
---@field success fun(operation: OverlayCalculatorOperation, details: string|nil)
---@field failure fun(err: OverlayCalculatorError)

---@type logger.logger|nil
local parent_log = ...

---@type logger.logger|nil
local log = parent_log

if parent_log ~= nil and parent_log.with_prefix ~= nil then
    local ok, child_log = pcall(function()
        return parent_log:with_prefix("C# bridge")
    end)

    if ok and child_log ~= nil then
        log = child_log
    end
end

---@type OverlayCalculatorTracing
local tracing = {}

---Writes one TRACE line when a compatible logger was provided.
---@param message string
---@return nil
local function write(message)
    if log ~= nil and log.trace ~= nil then
        log:trace(message)
    end
end

---Logs the start of an overlay calculator operation before calling into C#.
---@param operation OverlayCalculatorOperation
---@param details string|nil
---@return nil
function tracing.call(operation, details)
    local message = string.format("[overlay_calculator.%s] request", operation)

    if details ~= nil and details ~= "" then
        message = string.format("%s %s", message, details)
    end

    write(message)
end

---Logs the successful completion of an overlay calculator operation.
---@param operation OverlayCalculatorOperation
---@param details string|nil
---@return nil
function tracing.success(operation, details)
    local message = string.format("[overlay_calculator.%s] ok", operation)

    if details ~= nil and details ~= "" then
        message = string.format("%s %s", message, details)
    end

    write(message)
end

---Logs the failed completion of an overlay calculator operation.
---@param err OverlayCalculatorError
---@return nil
function tracing.failure(err)
    write(
        string.format("[overlay_calculator.%s] fail code=%s message=%s", err.operation, err.code, tostring(err.message))
    )
end

return tracing
