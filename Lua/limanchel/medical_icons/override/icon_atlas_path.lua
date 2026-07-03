---@class OverrideIconAtlasPath
---@field resolve fun(storage: Storage, icon_atlas_path: string): string

---@type OverrideIconAtlasPath
local icon_atlas_path = {}

---@param err StorageError|any
---@return string
---Formats storage errors without assuming every C# bridge failure has the same shape.
local function describe_storage_error(err)
    if err == nil then
        return "unknown"
    end

    local ok, message = pcall(function()
        return err.message or err.code
    end)
    if ok and message ~= nil then
        return tostring(message)
    end

    return tostring(err)
end

---@param storage Storage
---@param storage_path string
---@return string
---Resolves a storage-relative generated icon atlas path to a real filesystem path.
function icon_atlas_path.resolve(storage, storage_path)
    if storage == nil then
        error("storage is required")
    end
    if storage_path == nil or storage_path == "" then
        error("icon_atlas_path is required")
    end

    local exists, exists_err = storage.exists(storage_path)
    if exists_err ~= nil then
        error(string.format("icon atlas storage exists check failed: %s", describe_storage_error(exists_err)))
    end
    if exists ~= true then
        error("icon atlas does not exist in storage: " .. storage_path)
    end

    local full_path, full_path_err = storage.get_full_path(storage_path)
    if full_path_err ~= nil then
        error(string.format("icon atlas full path resolve failed: %s", describe_storage_error(full_path_err)))
    end
    if full_path == nil or full_path == "" then
        error("icon atlas full path is empty: " .. storage_path)
    end

    return full_path
end

return icon_atlas_path
