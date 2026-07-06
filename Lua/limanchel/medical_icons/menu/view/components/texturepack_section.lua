local _, LUA_PATH, log = ...

---@type MenuComponentUtils
local utils = assert(loadfile(LUA_PATH .. "/menu/view/components/utils.lua"))(nil, LUA_PATH, log)

local DISCUSSION_URL = "https://steamcommunity.com/workshop/filedetails/discussion/3748775860/572668324079492274/"

---@class TexturepackSection
---@field bind fun(ui: ui_runtime.Tree, registry: Registry, draft_settings: settings, on_texturepack_changed: fun())

---@type TexturepackSection
local texturepack_section = {}

---@param texturepack TexturepackAssets|nil
---@return integer
local function get_item_count(texturepack)
    if texturepack == nil or texturepack.item_atlas == nil then
        return 0
    end
    return #texturepack.item_atlas
end

---@param registry Registry
---@param texturepack_name string
---@return string
local function get_item_count_text(registry, texturepack_name)
    return tostring(get_item_count(registry.texturepacks[texturepack_name])) .. " base icons"
end

---@param ui ui_runtime.Tree
---@param registry Registry
---@param draft_settings settings
---@param on_texturepack_changed fun()
function texturepack_section.bind(ui, registry, draft_settings, on_texturepack_changed)
    local hint =
        ui:get("window_content.body.settings_column.texture_section.texture_section_content.texture_row.texture_hint")
    local dropdown = ui:get(
        "window_content.body.settings_column.texture_section.texture_section_content.texture_row.texture_dropdown"
    )
    local discussion_link = ui:get(
        "window_content.body.settings_column.texture_section.texture_section_content.texturepack_info_card.texturepack_info_content.texturepack_info_link_row.texturepack_info_link"
    )

    local function refresh_hint()
        hint:as_text():set_text(get_item_count_text(registry, draft_settings.texturepack))
    end

    dropdown:as_dropdown():set_items(registry.texturepack_names)
    dropdown:as_dropdown():set_selected(draft_settings.texturepack)
    refresh_hint()

    dropdown:as_dropdown():on_selected(function(selected_texturepack_name)
        local next_texturepack = tostring(selected_texturepack_name)
        if draft_settings.texturepack ~= next_texturepack then
            draft_settings.texturepack = next_texturepack
            refresh_hint()
            on_texturepack_changed()
        end
    end)

    discussion_link:as_button():on_click(function()
        return utils.open_url(DISCUSSION_URL)
    end)
end

return texturepack_section
