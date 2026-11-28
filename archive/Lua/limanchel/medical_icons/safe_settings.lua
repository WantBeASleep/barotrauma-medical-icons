---@type string
local MOD_PATH

---@type string
local LUA_PATH

---@type logger.logger
local log

---@type errors.Lib
local errors

MOD_PATH, LUA_PATH, log, errors = ...

---@type schemas
local schema = assert(loadfile(LUA_PATH .. "/schema/init.lua"))(MOD_PATH, LUA_PATH)

---@type storage.Service|nil
local storage

-- The module always keeps the active settings in memory. Storage is only a
-- persistence layer and can disappear without breaking the menu.
---@type settings
local settings = {}

local STORAGE_TYPE_NAME = "MedicalIcons.Storage"
local STORAGE_EXCEPTION_TYPE_NAME = "MedicalIcons.StorageException"
local SETTINGS_PATH = "medical-icons/settings.json"

---@class SafeSettings
---@field init fun()
---@field safe_get_settings fun(): settings
---@field safe_save fun(new_settings: settings): boolean

---@type SafeSettings
local safe_settings = {}

---@param err errors.Error|any
---@return string
local function get_storage_error(err)
    return tostring(err)
end

---@param err errors.Error|any
---@return nil
local function disable_storage(err)
    storage = nil

    if log ~= nil and log.debug ~= nil then
        log:debug(string.format("settings storage disabled: %s", get_storage_error(err)))
    end
end

---@return nil
local function save_to_storage()
    if storage == nil then
        return
    end

    local ok, err = pcall(function()
        storage:save_string(SETTINGS_PATH, schema.settings.serialize(settings))
    end)
    if not ok then
        disable_storage(err)
    end
end

-- Loads settings from storage once during init. Runtime reads use memory only.
---@return nil
local function load_from_storage()
    if storage == nil then
        return
    end

    local load_ok, content = pcall(function()
        return storage:load_string(SETTINGS_PATH)
    end)
    if not load_ok then
        local err = content
        disable_storage(err)
        return
    end

    if content == nil then
        save_to_storage()
        return
    end

    local parse_ok, loaded_settings = pcall(schema.settings.parse, content)
    if parse_ok then
        settings = schema.settings.copy(loaded_settings)
        return
    end

    -- Bad stored data is the only case where we intentionally reset to defaults.
    settings = schema.settings.get_defaults()
    if log ~= nil and log.warn ~= nil then
        log:warn(string.format("invalid settings in storage; using defaults: %s", tostring(loaded_settings)))
    end
    save_to_storage()
end

---@return nil
function safe_settings.init()
    settings = schema.settings.get_defaults()
    storage = nil

    local ok, result = pcall(function()
        LuaUserData.RegisterType(STORAGE_EXCEPTION_TYPE_NAME)
        LuaUserData.RegisterType(STORAGE_TYPE_NAME)

        local cs_storage = LuaUserData.CreateStatic(STORAGE_TYPE_NAME)

        return assert(loadfile(LUA_PATH .. "/lib/csharp/storage/storage.lua"))({
            module_path = LUA_PATH .. "/lib/csharp/storage",
            errors = errors,
        }).new({
            logger = log,
            cs_storage = cs_storage,
        })
    end)

    if ok then
        ---@cast result storage.Service
        storage = result
        load_from_storage()
    elseif log ~= nil and log.debug ~= nil then
        log:debug(string.format("settings storage unavailable: %s", tostring(result)))
    end
end

---@return settings
function safe_settings.safe_get_settings()
    return schema.settings.copy(settings)
end

---@param new_settings settings
---@throws schemas_error
---@return boolean
function safe_settings.safe_save(new_settings)
    schema.settings.validate(new_settings)
    settings = schema.settings.copy(new_settings)
    save_to_storage()
    return true
end

return safe_settings
