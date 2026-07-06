---@class AtlasComposerDtoFactory
---@field new fun(csharp_types: AtlasComposerCSharpTypes, error_factory: AtlasComposerErrorFactory): AtlasComposerDtoFactoryInstance

---@class AtlasComposerDtoFactoryInstance
---@field create_overlay_apply fun(spec: AtlasComposerOverlayApplySpec): AtlasOverlayApply|nil, AtlasComposerError|nil
---@field create_overlay_pack_operation fun(spec: AtlasComposerOverlayPackOperationSpec): AtlasOverlayPackOperation|nil, AtlasComposerError|nil
---@field create_overlay_pack_operations fun(specs: AtlasComposerOverlayPackOperationSpec[]): AtlasOverlayPackOperation[]|nil, AtlasComposerError|nil

---@type AtlasComposerDtoFactory
local dto_factory = {}

local OPERATION = {
    compose = "compose",
}

---Creates a factory bound to the currently registered C# DTO wrappers.
---@param csharp_types AtlasComposerCSharpTypes
---@param error_factory AtlasComposerErrorFactory
---@return AtlasComposerDtoFactoryInstance
function dto_factory.new(csharp_types, error_factory)
    ---@type AtlasComposerDtoFactoryInstance
    local instance = {}

    ---Converts a Lua array table into a typed CLR array for LuaCs method binding.
    ---@param values table
    ---@param element_type any
    ---@return any|nil csharp_array
    ---@return AtlasComposerError|nil err
    local function create_csharp_array(values, element_type)
        local ok, result = pcall(function()
            return LuaUserData.CreateUserDataFromType(values, element_type:MakeArrayType())
        end)

        if not ok then
            return nil, error_factory.new(OPERATION.compose, result)
        end

        return result, nil
    end

    ---Creates one C# overlay-application DTO from a plain Lua spec.
    ---@param spec AtlasComposerOverlayApplySpec
    ---@return AtlasOverlayApply|nil csharp_overlay
    ---@return AtlasComposerError|nil err
    function instance.create_overlay_apply(spec)
        local ok, result = pcall(function()
            return csharp_types.overlay_apply.init(
                spec.OverlayAtlasSourceX,
                spec.OverlayAtlasSourceY,
                spec.OverlayAtlasSourceWidth,
                spec.OverlayAtlasSourceHeight,
                spec.OutputAtlasIconX,
                spec.OutputAtlasIconY
            )
        end)

        if not ok then
            return nil, error_factory.new(OPERATION.compose, result)
        end

        return result, nil
    end

    ---Creates all C# overlay-application DTOs for one overlaypack operation.
    ---@param specs AtlasComposerOverlayApplySpec[]
    ---@return AtlasOverlayApply[]|nil csharp_overlays
    ---@return AtlasComposerError|nil err
    local function create_overlay_applies(specs)
        local csharp_overlays = {}

        -- Preserve DTO array order; each item is read by index for clearer error handling.
        for index in ipairs(specs) do
            local csharp_overlay, overlay_err = instance.create_overlay_apply(specs[index])
            if csharp_overlay == nil then
                return nil, overlay_err
            end

            csharp_overlays[index] = csharp_overlay
        end

        return create_csharp_array(csharp_overlays, csharp_types.overlay_apply_type)
    end

    ---Creates one C# overlaypack operation DTO from a plain Lua spec.
    ---@param spec AtlasComposerOverlayPackOperationSpec
    ---@return AtlasOverlayPackOperation|nil csharp_operation
    ---@return AtlasComposerError|nil err
    function instance.create_overlay_pack_operation(spec)
        local csharp_overlays, overlays_err = create_overlay_applies(spec.Overlays)
        if csharp_overlays == nil then
            return nil, overlays_err
        end

        local ok, result = pcall(function()
            return csharp_types.overlay_pack_operation.init(
                spec.OverlayPackAtlasPath,
                spec.OverlayOffsetWithinIconX,
                spec.OverlayOffsetWithinIconY,
                spec.OverlayScale,
                csharp_overlays
            )
        end)

        if not ok then
            return nil, error_factory.new(OPERATION.compose, result)
        end

        return result, nil
    end

    ---Creates every C# overlaypack operation DTO expected by AtlasComposer.Compose.
    ---@param specs AtlasComposerOverlayPackOperationSpec[]
    ---@return AtlasOverlayPackOperation[]|nil csharp_operations
    ---@return AtlasComposerError|nil err
    function instance.create_overlay_pack_operations(specs)
        local csharp_operations = {}

        for index, spec in ipairs(specs) do
            local csharp_operation, operation_err = instance.create_overlay_pack_operation(spec)
            if csharp_operation == nil then
                return nil, operation_err
            end

            csharp_operations[index] = csharp_operation
        end

        return create_csharp_array(csharp_operations, csharp_types.overlay_pack_operation_type)
    end

    return instance
end

return dto_factory
