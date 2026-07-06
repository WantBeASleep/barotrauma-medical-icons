---@class AtlasOutputPath
---@field name string
---@field storage_path string

---@class AtlasOutputPathBuilder
---@field resolve fun(settings: settings): AtlasOutputPath

local _, LUA_PATH = ...

---@type AtlasNaming
local atlas_naming = assert(loadfile(LUA_PATH .. "/atlas_naming.lua"))()

---@type AtlasOutputPathBuilder
local output_path = {}

local STORAGE_ATLAS_DIR = "medical-icons/atlases"
local ATLAS_EXTENSION = ".png"

---@param atlas_name string
---@return string
---Builds the Storage-relative PNG path expected by the C# atlas composer.
local function build_storage_path(atlas_name)
    return STORAGE_ATLAS_DIR .. "/" .. atlas_name .. ATLAS_EXTENSION
end

---@param settings settings
---@return AtlasOutputPath output
function output_path.resolve(settings)
    local atlas_name = atlas_naming.build(settings)
    local storage_path = build_storage_path(atlas_name)

    return {
        name = atlas_name,
        storage_path = storage_path,
    }
end

return output_path
