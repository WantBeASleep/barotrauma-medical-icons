---@class AtlasComposerCSharpTypes
---@field composer AtlasComposerUserData
---@field overlay_apply any
---@field overlay_apply_type any
---@field overlay_pack_operation any
---@field overlay_pack_operation_type any

---@class AtlasComposerOptions
---@field composer_type_name string|nil
---@field exception_type_name string|nil
---@field storage_exception_type_name string|nil
---@field overlay_apply_type_name string|nil
---@field overlay_pack_operation_type_name string|nil
---@field csharp_composer AtlasComposerUserData|nil

---@class AtlasComposerCSharpBridge
---@field init fun(options: AtlasComposerOptions): AtlasComposerCSharpTypes|nil, AtlasComposerError|nil

local error_factory = ...

---@type AtlasComposerCSharpBridge
local csharp_bridge = {}

local DEFAULT_COMPOSER_TYPE_NAME = "MedicalIcons.AtlasComposer"
local DEFAULT_EXCEPTION_TYPE_NAME = "MedicalIcons.AtlasComposerException"
local DEFAULT_STORAGE_EXCEPTION_TYPE_NAME = "MedicalIcons.StorageException"
local DEFAULT_OVERLAY_APPLY_TYPE_NAME = "MedicalIcons.AtlasOverlayApply"
local DEFAULT_OVERLAY_PACK_OPERATION_TYPE_NAME = "MedicalIcons.AtlasOverlayPackOperation"
local SYSTEM_TYPE_NAME = "System.Type"

local OPERATION = {
    init = "init",
}

---Registers one LuaCs-visible C# type.
---@param type_name string
---@return any|nil descriptor
---@return AtlasComposerError|nil err
local function register_type_descriptor(type_name)
    local register_ok, register_result = pcall(function()
        return LuaUserData.RegisterType(type_name)
    end)

    if not register_ok or register_result == nil then
        return nil, error_factory.new(OPERATION.init, register_result)
    end

    return register_result, nil
end

---Registers one LuaCs-visible C# type.
---@param type_name string
---@return boolean ok
---@return AtlasComposerError|nil err
local function register_type(type_name)
    local descriptor, err = register_type_descriptor(type_name)
    if descriptor == nil then
        return false, err
    end

    return true, nil
end

---Registers one LuaCs-visible C# type and creates its static wrapper.
---@param type_name string
---@return any|nil csharp_static
---@return AtlasComposerError|nil err
local function create_static_from_registered_type(type_name)
    local create_ok, create_result = pcall(function()
        return LuaUserData.CreateStatic(type_name)
    end)

    if not create_ok or create_result == nil then
        return nil, error_factory.new(OPERATION.init, create_result)
    end

    return create_result, nil
end

---Registers one LuaCs-visible C# type and creates its static wrapper.
---@param type_name string
---@return any|nil csharp_static
---@return AtlasComposerError|nil err
local function create_static(type_name)
    local register_ok, register_err = register_type(type_name)
    if not register_ok then
        return nil, register_err
    end

    return create_static_from_registered_type(type_name)
end

---Reads the CLR System.Type from a LuaCs userdata descriptor.
---@param descriptor any
---@return any|nil clr_type
---@return AtlasComposerError|nil err
local function get_descriptor_type(descriptor)
    local ok, result = pcall(function()
        return descriptor.Type
    end)

    if not ok or result == nil then
        return nil, error_factory.new(OPERATION.init, result)
    end

    return result, nil
end

---Registers returned-only exception types so Lua can read their public fields.
---@param options AtlasComposerOptions
---@return boolean ok
---@return AtlasComposerError|nil err
local function register_exception_types(options)
    local exception_ok, exception_err = register_type(options.exception_type_name or DEFAULT_EXCEPTION_TYPE_NAME)
    if not exception_ok then
        return false, exception_err
    end

    local storage_exception_ok, storage_exception_err =
        register_type(options.storage_exception_type_name or DEFAULT_STORAGE_EXCEPTION_TYPE_NAME)
    if not storage_exception_ok then
        return false, storage_exception_err
    end

    return true, nil
end

---Registers all C# types used by the atlas composer and returns callable wrappers.
---@param options AtlasComposerOptions
---@return AtlasComposerCSharpTypes|nil csharp_types
---@return AtlasComposerError|nil err
function csharp_bridge.init(options)
    local composer = options.csharp_composer
    local overlay_apply_type_name = options.overlay_apply_type_name or DEFAULT_OVERLAY_APPLY_TYPE_NAME
    local overlay_pack_operation_type_name = options.overlay_pack_operation_type_name
        or DEFAULT_OVERLAY_PACK_OPERATION_TYPE_NAME

    local system_type_ok, system_type_err = register_type(SYSTEM_TYPE_NAME)
    if not system_type_ok then
        return nil, system_type_err
    end

    if composer == nil then
        local composer_err = nil
        composer, composer_err = create_static(options.composer_type_name or DEFAULT_COMPOSER_TYPE_NAME)
        if composer == nil then
            return nil, composer_err
        end
    end

    local overlay_apply_descriptor, overlay_apply_descriptor_err = register_type_descriptor(overlay_apply_type_name)
    if overlay_apply_descriptor == nil then
        return nil, overlay_apply_descriptor_err
    end

    local overlay_apply, overlay_apply_err = create_static_from_registered_type(overlay_apply_type_name)
    if overlay_apply == nil then
        return nil, overlay_apply_err
    end

    local overlay_pack_operation_descriptor, overlay_pack_operation_descriptor_err =
        register_type_descriptor(overlay_pack_operation_type_name)
    if overlay_pack_operation_descriptor == nil then
        return nil, overlay_pack_operation_descriptor_err
    end

    local overlay_pack_operation, overlay_pack_operation_err =
        create_static_from_registered_type(overlay_pack_operation_type_name)
    if overlay_pack_operation == nil then
        return nil, overlay_pack_operation_err
    end

    local exceptions_ok, exceptions_err = register_exception_types(options)
    if not exceptions_ok then
        return nil, exceptions_err
    end

    local overlay_apply_type, overlay_apply_type_err = get_descriptor_type(overlay_apply_descriptor)
    if overlay_apply_type == nil then
        return nil, overlay_apply_type_err
    end

    local overlay_pack_operation_type, overlay_pack_operation_type_err =
        get_descriptor_type(overlay_pack_operation_descriptor)
    if overlay_pack_operation_type == nil then
        return nil, overlay_pack_operation_type_err
    end

    ---@cast composer AtlasComposerUserData
    return {
        composer = composer,
        overlay_apply = overlay_apply,
        overlay_apply_type = overlay_apply_type,
        overlay_pack_operation = overlay_pack_operation,
        overlay_pack_operation_type = overlay_pack_operation_type,
    },
        nil
end

return csharp_bridge
