---@class MenuWindow
---@field init fun()
---@field open fun(bind_components: fun(ui: ui_runtime.Tree))
---@field close fun()

---@type string
local MOD_PATH

---@type string
local LUA_PATH

MOD_PATH, LUA_PATH = ...

local ui_runtime = assert(loadfile(LUA_PATH .. "/lib/ui_runtime/init.lua"))({
    mod_path = MOD_PATH,
    lua_path = LUA_PATH,
})

local LAYOUT_PATH = MOD_PATH .. "/Lua/limanchel/medical_icons/menu/view/layouts/main.json"

---@type MenuWindow
local window = {}

---@type ui_runtime.Tree|nil
local menu_tree = nil

---@type table|nil
local cached_layout = nil

---@return nil
function window.init()
    -- Keep init free of GUI construction; Barotrauma's pause menu tree only
    -- exists while the menu is open, so components are built in open().
end

-- Removes only this mod's menu window. The pause-menu button is managed by
-- pause_menu.lua because it belongs to the pause menu list.
function window.close()
    if menu_tree ~= nil then
        menu_tree.root:remove()
    end

    menu_tree = nil
end

-- Builds the settings window and returns the rendered tree to the controller
-- for project-specific data binding.
---@param bind_components fun(ui: ui_runtime.Tree)
function window.open(bind_components)
    if GUI.PauseMenu == nil then
        return
    end

    window.close()

    if cached_layout == nil then
        cached_layout = ui_runtime.load_layout(LAYOUT_PATH)
    end

    menu_tree = ui_runtime.render(cached_layout, GUI.PauseMenu.RectTransform, {
        mod_path = MOD_PATH,
    })

    bind_components(menu_tree)
end

return window
