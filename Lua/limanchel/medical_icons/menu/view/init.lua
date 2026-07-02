---@class MenuView
---@field init fun(menu_registry: Registry)
---@field open fun(settings: settings, bind_components: fun(ui: ui_runtime.Tree, draft_settings: settings, callbacks: MenuViewCallbacks), callbacks: MenuViewCallbacks)
---@field close fun()

---@class MenuViewCallbacks
---@field apply fun(new_settings: settings)
---@field close fun()
---@field reset fun()

---@type string
local MOD_PATH

---@type string
local LUA_PATH

MOD_PATH, LUA_PATH = ...

---@type schemas
local schemas = assert(loadfile(LUA_PATH .. "/schema/init.lua"))(MOD_PATH, LUA_PATH)

local ui_runtime = assert(loadfile(LUA_PATH .. "/lib/ui_runtime/init.lua"))({
    mod_path = MOD_PATH,
    lua_path = LUA_PATH,
})

local LAYOUT_PATH = MOD_PATH .. "/Lua/limanchel/medical_icons/ui/layouts/medical_icons_static.json"

---@type MenuView
local view = {}

---@type ui_runtime.Tree|nil
local menu_tree = nil

---@type table|nil
local cached_layout = nil

---@param _ Registry
---@return nil
function view.init(_)
    -- Keep init free of GUI construction; Barotrauma's pause menu tree only
    -- exists while the menu is open, so components are built in open().
end

-- Removes only this mod's menu window. The pause-menu button is managed by
-- pause_menu.lua because it belongs to the pause menu list.
function view.close()
    if menu_tree ~= nil then
        menu_tree.root:remove()
    end

    menu_tree = nil
end

-- Builds the settings window from the current settings state.
---@param settings settings
---@param bind_components fun(ui: ui_runtime.Tree, draft_settings: settings, callbacks: MenuViewCallbacks)
---@param callbacks MenuViewCallbacks
function view.open(settings, bind_components, callbacks)
    if GUI.PauseMenu == nil then
        return
    end

    view.close()

    -- The controller owns persisted settings. The view edits a draft copy until
    -- the user applies it.
    local draft_settings = schemas.settings.copy(settings)

    if cached_layout == nil then
        cached_layout = ui_runtime.load_layout(LAYOUT_PATH)
    end

    menu_tree = ui_runtime.render(cached_layout, GUI.PauseMenu.RectTransform, {
        mod_path = MOD_PATH,
    })

    bind_components(menu_tree, draft_settings, callbacks)
end

return view
