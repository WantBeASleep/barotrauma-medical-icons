---@class AtlasComposerTracing
---@field call fun(operation: AtlasComposerOperation, details: string|nil)
---@field success fun(operation: AtlasComposerOperation, details: string|nil)
---@field failure fun(err: AtlasComposerError)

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

---@type AtlasComposerTracing
local tracing = {}

---Writes one TRACE line when a compatible logger was provided.
---@param message string
---@return nil
local function write(message)
    if log ~= nil and log.trace ~= nil then
        log:trace(message)
    end
end

---Logs the start of an atlas composer operation before calling into C#.
---@param operation AtlasComposerOperation
---@param details string|nil
---@return nil
function tracing.call(operation, details)
    local message = string.format("[atlas_composer.%s] request", operation)

    if details ~= nil and details ~= "" then
        message = string.format("%s %s", message, details)
    end

    write(message)
end

---Logs the successful completion of an atlas composer operation.
---@param operation AtlasComposerOperation
---@param details string|nil
---@return nil
function tracing.success(operation, details)
    local message = string.format("[atlas_composer.%s] ok", operation)

    if details ~= nil and details ~= "" then
        message = string.format("%s %s", message, details)
    end

    write(message)
end

---Logs the failed completion of an atlas composer operation.
---@param err AtlasComposerError
---@return nil
function tracing.failure(err)
    write(string.format("[atlas_composer.%s] fail code=%s message=%s", err.operation, err.code, tostring(err.message)))
end

return tracing
