local _, LUA_PATH, log = ...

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

-- The controller is the menu coordinator: it does not build GUI components or
-- persist settings itself, it only connects the settings model, registry data,
-- and view callbacks.
---@class MenuController
---@field init fun(settings: SafeSettings, menu_view: MenuView, menu_registry: Registry)
---@field open fun()
---@field close fun()

---@type MenuController
local controller = {}

---@param settings SafeSettings
---@param menu_view MenuView
---@param menu_registry Registry
function controller.init(settings, menu_view, menu_registry)
    -- Runtime collaborators are injected during init; shared technical context
    -- such as the logger arrives through the loader call.
    settings_manager = settings
    view = menu_view
    registry = menu_registry
    texturepack_section = assert(loadfile(LUA_PATH .. "/menu/view/components/texturepack_section.lua"))(nil, LUA_PATH)
    steam_callout = assert(loadfile(LUA_PATH .. "/menu/view/components/steam_callout.lua"))(nil, LUA_PATH)
    overlays_section = assert(loadfile(LUA_PATH .. "/menu/view/components/overlays_section.lua"))(nil, LUA_PATH)
    preview_section = assert(loadfile(LUA_PATH .. "/menu/view/components/preview_section.lua"))(nil, LUA_PATH)
    actions = assert(loadfile(LUA_PATH .. "/menu/view/components/actions.lua"))(nil, LUA_PATH)
end

function controller.close()
    view.close()
end

function controller.open()
    -- safe_get_settings returns a copy; this draft belongs to the open menu
    -- session until the user applies or discards it.
    local draft_settings = settings_manager.safe_get_settings()
    local callbacks = {
        apply = function(new_settings)
            -- Keep validation and storage failures visible to callers such as
            -- pause_menu, while still logging the specific apply failure here.
            local apply_ok, apply_err = pcall(function()
                settings_manager.safe_save(new_settings)
            end)
            if not apply_ok then
                log.error(string.format("settings apply failed: %s", tostring(apply_err)))
                error(apply_err)
            end
        end,
        close = controller.close,
        reset = function()
            controller.open()
        end,
    }

    view.open(function(ui)
        local refresh_overlays
        local refresh_preview

        steam_callout.bind(ui)
        texturepack_section.bind(ui, registry, draft_settings, function()
            if refresh_overlays ~= nil then
                refresh_overlays()
            end
            if refresh_preview ~= nil then
                refresh_preview()
            end
        end)
        refresh_overlays = overlays_section.bind(ui, registry, draft_settings, function()
            if refresh_preview ~= nil then
                refresh_preview()
            end
        end)
        refresh_preview = preview_section.bind(ui, registry, draft_settings)
        actions.bind(ui, draft_settings, callbacks.apply, callbacks.close, callbacks.reset)
    end)
end

return controller
