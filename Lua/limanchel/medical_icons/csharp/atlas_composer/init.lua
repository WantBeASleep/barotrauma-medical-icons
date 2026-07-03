---@alias AtlasComposerOperation
---| '"init"'
---| '"compose"'

---@class AtlasComposer
---@field init fun()
---@field compose fun(input_atlas_path: string, output_storage_path: string, operations: AtlasComposerOverlayPackOperationSpec[]): string|nil, AtlasComposerError|nil

local _, lua_path, log = ...

local module_path = lua_path .. "/csharp/atlas_composer"
local error_factory = assert(loadfile(module_path .. "/error_factory.lua"))()
local tracing = assert(loadfile(module_path .. "/tracing.lua"))(log)
local csharp_bridge = assert(loadfile(module_path .. "/csharp_bridge.lua"))(error_factory)
local dto_factory_module = assert(loadfile(module_path .. "/dto_factory.lua"))()

---@type AtlasComposer
local atlas_composer = {}

local OPERATION = {
    init = "init",
    compose = "compose",
}

---@class AtlasComposerDescriptors
---@field csharp_composer AtlasComposerUserData|nil
---@field dto_factory AtlasComposerDtoFactoryInstance|nil

---@type AtlasComposerDescriptors
local descriptors = {
    csharp_composer = nil,
    dto_factory = nil,
}

---Resets cached C# handles before C# registration.
---@return nil
local function reset_descriptors()
    descriptors.csharp_composer = nil
    descriptors.dto_factory = nil
end

---Initializes all C# helpers needed by the atlas composer.
---@return nil
function atlas_composer.init()
    tracing.call(OPERATION.init, nil)
    reset_descriptors()

    local csharp_types, init_err = csharp_bridge.init({})
    if csharp_types == nil then
        tracing.failure(init_err)
        error(string.format("atlas composer C# init failed: code=%s; message=%s", init_err.code, init_err.message))
    end

    descriptors.csharp_composer = csharp_types.composer
    descriptors.dto_factory = dto_factory_module.new(csharp_types, error_factory)
    tracing.success(OPERATION.init, nil)
end

---Calls the C# atlas composer. File IO, texture loading, and alpha blending live in C#.
---@param input_atlas_path string
---@param output_storage_path string
---@param operations AtlasComposerOverlayPackOperationSpec[]
---@return string|nil output_storage_path
---@return AtlasComposerError|nil err
function atlas_composer.compose(input_atlas_path, output_storage_path, operations)
    tracing.call(OPERATION.compose, nil)

    local csharp_operations, operations_err = descriptors.dto_factory.create_overlay_pack_operations(operations)
    if csharp_operations == nil then
        tracing.failure(operations_err)
        return nil, operations_err
    end

    local ok, result = pcall(function()
        return descriptors.csharp_composer.Compose(input_atlas_path, output_storage_path, csharp_operations)
    end)

    if not ok then
        local err = error_factory.new(OPERATION.compose, result)
        tracing.failure(err)
        return nil, err
    end

    tracing.success(OPERATION.compose, string.format("applied=%s", tostring(result)))
    return output_storage_path, nil
end

return atlas_composer
