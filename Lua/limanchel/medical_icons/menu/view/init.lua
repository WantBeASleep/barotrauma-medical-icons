---@class MenuView
---@field init fun(menu_registry: Registry)
---@field open fun(bind_components: fun(ui: ui_runtime.Tree))
---@field close fun()

---@type string
local MOD_PATH

---@type string
local LUA_PATH

MOD_PATH, LUA_PATH = ...

---@type MenuWindow
local window = assert(loadfile(LUA_PATH .. "/menu/view/window.lua"))(MOD_PATH, LUA_PATH)

---@type MenuView
local view = {}

---@param _ Registry
---@return nil
function view.init(_)
    window.init()
end

function view.close()
    window.close()
end

---@param bind_components fun(ui: ui_runtime.Tree)
function view.open(bind_components)
    window.open(bind_components)
end

return view
