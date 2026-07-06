---@type string
local MOD_PATH

---@type string
local LUA_PATH

---@type logger.logger
local log

---@type errors.Lib
local errors

-- The loader passes shared technical context through assert(loadfile(...))(...).
MOD_PATH, LUA_PATH, log, errors = ...

---@class MedicalIconsMenu
---@field init fun()

---@type MedicalIconsMenu
local menu = {}

local STORAGE_TYPE_NAME = "MedicalIcons.Storage"
local STORAGE_EXCEPTION_TYPE_NAME = "MedicalIcons.StorageException"

---@return storage.Service
local function create_storage()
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
end

---@return nil
function menu.init()
    ---@type SafeSettings
    local settings = assert(loadfile(LUA_PATH .. "/safe_settings.lua"))(MOD_PATH, LUA_PATH, log, errors)
    ---@type Config
    local config = assert(loadfile(LUA_PATH .. "/config.lua"))()
    ---@type Registry
    local registry = assert(loadfile(LUA_PATH .. "/registry.lua"))(MOD_PATH, LUA_PATH, errors)
    ---@type MenuView
    local view = assert(loadfile(LUA_PATH .. "/menu/view/init.lua"))(MOD_PATH, LUA_PATH)
    ---@type MenuController
    local controller = assert(loadfile(LUA_PATH .. "/menu/controller.lua"))(MOD_PATH, LUA_PATH, log)
    ---@type PauseMenu
    local pause_menu = assert(loadfile(LUA_PATH .. "/menu/pause_menu.lua"))(MOD_PATH, LUA_PATH, log)
    ---@type AtlasComposer
    local atlas_composer = assert(loadfile(LUA_PATH .. "/csharp/atlas_composer/init.lua"))(MOD_PATH, LUA_PATH, log)
    ---@type AtlasBuilder
    local atlas_builder = assert(loadfile(LUA_PATH .. "/atlas_builder/init.lua"))(MOD_PATH, LUA_PATH, log)
    ---@type MedicalIconsOverride
    local override = assert(loadfile(LUA_PATH .. "/override/init.lua"))(MOD_PATH, LUA_PATH, log)
    ---@type storage.Service
    local storage = create_storage()

    local init_ok, init_err = pcall(function()
        registry.init()
        settings.init()
        atlas_composer.init()
        atlas_builder.init({
            registry = registry,
            atlas_composer = atlas_composer,
        })
        view.init(registry)
        controller.init(settings, view, registry, atlas_builder, override, config, storage)
        -- Startup uses the saved settings immediately so item prefabs are
        -- already repointed before the menu Apply button is pressed.
        local startup_settings = settings.safe_get_settings()
        local startup_build_result, startup_build_err = atlas_builder.build(startup_settings)
        if startup_build_result == nil then
            error(startup_build_err)
        end
        log:debug(string.format("startup atlas built: path=%s", startup_build_result.storage_path))
        override.apply(startup_settings.texturepack, startup_build_result.storage_path, registry, config, storage)
        pause_menu.init(controller)
    end)
    if not init_ok then
        log:error(string.format("Medical Icons menu init failed: %s", tostring(init_err)))
        error(init_err)
    end

    Hook.Patch("Barotrauma.GUI", "TogglePauseMenu", {}, function(_, _)
        ---@diagnostic disable-next-line: missing-return
        pause_menu.sync_button()
    end, Hook.HookMethodType.After)

    Game.AddCommand("medical_icons", "Opens the Medical Icons menu.", function()
        local ok, err = pcall(pause_menu.force_open)
        if not ok then
            log:error(string.format("menu command failed: %s", tostring(err)))
        end
    end)

    log:info("Medical Icons menu loaded")
end

return menu
