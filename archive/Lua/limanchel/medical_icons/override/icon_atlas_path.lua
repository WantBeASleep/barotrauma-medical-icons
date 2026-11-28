---@class OverrideIconAtlasPath
---@field resolve fun(storage: storage.Service, icon_atlas_path: string): string

---@type OverrideIconAtlasPath
local icon_atlas_path = {}

---@param storage storage.Service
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

    local exists = storage:exists(storage_path)
    if exists ~= true then
        error("icon atlas does not exist in storage: " .. storage_path)
    end

    local full_path = storage:get_full_path(storage_path)
    if full_path == nil or full_path == "" then
        error("icon atlas full path is empty: " .. storage_path)
    end

    return full_path
end

return icon_atlas_path
