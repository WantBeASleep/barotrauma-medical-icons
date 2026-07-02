---@class MenuActions
---@field create fun(parent: Barotrauma.GUIComponent, draft_settings: settings, on_apply: fun(new_settings: settings), on_close: fun(), on_reset: fun())
---@field bind fun(ui: ui_runtime.Tree, draft_settings: settings, on_apply: fun(new_settings: settings), on_close: fun(), on_reset: fun())

local _, LUA_PATH = ...

---@type MenuActions
local actions = {}

---@param rendered_ui ui_runtime.Tree
---@param draft_settings settings
---@param on_apply fun(new_settings: settings)
---@param on_close fun()
---@param on_reset fun()
---@return nil
function actions.bind(rendered_ui, draft_settings, on_apply, on_close, on_reset)
    rendered_ui:get("window_content.actions.cancel_button"):as_button():on_click(function()
        on_close()
        return true
    end)

    rendered_ui:get("window_content.actions.reset_button"):as_button():on_click(function()
        on_reset()
        return true
    end)

    rendered_ui:get("window_content.actions.apply_button"):as_button():on_click(function()
        on_apply(draft_settings)
        return true
    end)
end

return actions
