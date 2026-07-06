local MOD_PATH, LUA_PATH, log = ...

---@type schemas
local schema = assert(loadfile(LUA_PATH .. "/schema/init.lua"))(MOD_PATH, LUA_PATH)

---@type SafeSettings
local settings_manager

---@type MenuView
local view

---@type Registry
local registry

---@type TexturepackSection
local texturepack_section

---@type SteamCallout
local steam_callout

---@type OverlaysSection
local overlays_section

---@type PreviewSection
local preview_section

---@type MenuActions
local actions

---@type AtlasBuilder
local atlas_builder

---@type MedicalIconsOverride
local override

---@type Config
local config

---@type storage.Service
local storage

-- The controller is the menu coordinator: it does not build GUI components or
-- persist settings itself, it only connects the settings model, registry data,
-- and view callbacks.
---@class MenuController
---@field init fun(settings: SafeSettings, menu_view: MenuView, menu_registry: Registry, menu_atlas_builder: AtlasBuilder, icon_override: MedicalIconsOverride, menu_config: Config, menu_storage: storage.Service)
---@field open fun()
---@field close fun()

---@type MenuController
local controller = {}

---@param settings SafeSettings
---@param menu_view MenuView
---@param menu_registry Registry
---@param menu_atlas_builder AtlasBuilder
---@param icon_override MedicalIconsOverride
---@param menu_config Config
---@param menu_storage storage.Service
function controller.init(
    settings,
    menu_view,
    menu_registry,
    menu_atlas_builder,
    icon_override,
    menu_config,
    menu_storage
)
    -- Runtime collaborators are injected during init; shared technical context
    -- such as the logger arrives through the loader call.
    settings_manager = settings
    view = menu_view
    registry = menu_registry
    atlas_builder = menu_atlas_builder
    override = icon_override
    config = menu_config
    storage = menu_storage
    texturepack_section =
        assert(loadfile(LUA_PATH .. "/menu/view/components/texturepack_section.lua"))(nil, LUA_PATH, log)
    steam_callout = assert(loadfile(LUA_PATH .. "/menu/view/components/steam_callout.lua"))(nil, LUA_PATH, log)
    overlays_section = assert(loadfile(LUA_PATH .. "/menu/view/components/overlays_section.lua"))(nil, LUA_PATH)
    preview_section = assert(loadfile(LUA_PATH .. "/menu/view/components/preview_section/init.lua"))(nil, LUA_PATH, log)
    actions = assert(loadfile(LUA_PATH .. "/menu/view/components/actions.lua"))(nil, LUA_PATH)
end

function controller.close()
    view.close()
end

---@param err AtlasComposerError|errors.Error|any
---@return string
---Turns build failures into a compact log and thrown-error message.
local function get_atlas_build_error(err)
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

---@param draft_settings settings
local function open_with_draft(draft_settings)
    -- The draft belongs to the open menu session until the user applies,
    -- resets, or discards it.
    local callbacks = {
        save = function(new_settings)
            -- Apply first materializes the generated atlas for the chosen
            -- settings, then persists the same settings.
            local build_result, build_err = atlas_builder.build(new_settings)
            if build_result == nil then
                local message = get_atlas_build_error(build_err)
                log:error(string.format("atlas build failed: %s", message))
                error(message)
            end
            log:debug(string.format("atlas built: path=%s", build_result.storage_path))

            -- Runtime override must use the same settings that produced the
            -- generated icon atlas, before those settings become persistent.
            override.apply(new_settings.texturepack, build_result.storage_path, registry, config, storage)

            -- Keep validation and storage failures visible to callers such as
            -- pause_menu, while still logging the specific save failure here.
            local save_ok, save_err = pcall(function()
                settings_manager.safe_save(new_settings)
            end)
            if not save_ok then
                log:error(string.format("settings save failed: %s", tostring(save_err)))
                error(save_err)
            end
        end,
        cancel = controller.close,
        reset = function()
            open_with_draft(schema.settings.get_defaults())
        end,
    }

    view.open(function(ui)
        local refresh_preview

        steam_callout.bind(ui)
        texturepack_section.bind(ui, registry, draft_settings, function()
            if refresh_preview ~= nil then
                refresh_preview()
            end
        end)
        overlays_section.bind(ui, registry, draft_settings, function()
            if refresh_preview ~= nil then
                refresh_preview()
            end
        end)
        refresh_preview = preview_section.bind(ui, registry, draft_settings)
        actions.bind(ui, draft_settings, callbacks.save, callbacks.cancel, callbacks.reset)
    end)
end

function controller.open()
    -- safe_get_settings returns a copy of the saved in-memory settings.
    open_with_draft(settings_manager.safe_get_settings())
end

return controller
