---@class AtlasBuilderOptions
---@field registry Registry
---@field atlas_composer AtlasComposer

---@class AtlasBuildResult
---@field name string
---@field storage_path string

---@class AtlasBuilder
---@field init fun(options: AtlasBuilderOptions)
---@field build fun(settings: settings): AtlasBuildResult|nil, AtlasComposerError|nil

local _, LUA_PATH = ...

---@type AtlasOutputPathBuilder
local output_path = assert(loadfile(LUA_PATH .. "/atlas_builder/output_path.lua"))(nil, LUA_PATH)

---@type AtlasComposerOperationBuilder
local operation_builder = assert(loadfile(LUA_PATH .. "/atlas_builder/operation_builder.lua"))()

---@type Registry
local registry

---@type AtlasComposer
local atlas_composer

---@type AtlasBuilder
local atlas_builder = {}

---@param options AtlasBuilderOptions
---@return nil
function atlas_builder.init(options)
    registry = options.registry
    atlas_composer = options.atlas_composer
end

---@param settings settings
---@return AtlasBuildResult|nil result
---@return AtlasComposerError|nil err
function atlas_builder.build(settings)
    local composer_input = operation_builder.build(registry, settings)
    local output = output_path.resolve(settings)

    local storage_path, compose_err =
        atlas_composer.compose(composer_input.input_atlas_path, output.storage_path, composer_input.operations)

    if storage_path == nil then
        return nil, compose_err
    end

    return {
        name = output.name,
        storage_path = storage_path,
    }, nil
end

return atlas_builder
