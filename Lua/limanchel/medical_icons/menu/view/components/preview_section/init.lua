---@class PreviewSection
---@field bind fun(ui: ui_runtime.Tree, registry: Registry, draft_settings: settings): fun()

local _, LUA_PATH, log = ...

---@type logger.logger
-- The preview renderer forwards this logger into C# planning wrappers.
local preview_log = log

---@type RenderIconModule
local render_icon =
    assert(loadfile(LUA_PATH .. "/menu/view/components/preview_section/render_icon.lua"))(nil, LUA_PATH, preview_log)

---@type PreviewRenderDataModule
local prepare_render_data =
    assert(loadfile(LUA_PATH .. "/menu/view/components/preview_section/prepare_render_data.lua"))(nil, LUA_PATH)

---@type PreviewSection
local preview_section = {}

local LARGE_PREVIEW_SCALE = 3
local SAMPLE_PREVIEW_SCALE = 1
local SAMPLE_COUNT = 5

---@param texturepack TexturepackAssets|nil
---@return string[]
---Extracts item names for the preview dropdown from the selected texturepack.
local function get_item_names(texturepack)
    local names = {}
    if texturepack == nil then
        return names
    end

    for _, item in ipairs(texturepack.item_atlas) do
        table.insert(names, item.item)
    end

    return names
end

---@param item_names string[]
---@param item_name string|nil
---@return boolean
---Checks whether the current selection is still present after texturepack changes.
local function has_item(item_names, item_name)
    if item_name == nil then
        return false
    end

    for _, available_item_name in ipairs(item_names) do
        if available_item_name == item_name then
            return true
        end
    end

    return false
end

---@param item_names string[]
---@param selected_item string|nil
---@return string|nil
---Keeps the current item when possible, otherwise picks a stable useful default.
local function choose_item(item_names, selected_item)
    if has_item(item_names, selected_item) then
        return selected_item
    end
    if has_item(item_names, "antidama1") then
        return "antidama1"
    end
    return item_names[1]
end

---@param parent Barotrauma.GUIComponent
---@param render_data PreviewRenderData|nil
---@param display_scale integer
---Delegates preview drawing to the reusable icon renderer when data exists.
local function render_preview(parent, render_data, display_scale)
    if render_data == nil then
        return
    end

    render_icon.RenderIcon(parent, render_data.base, render_data.overlays, {
        display_scale = display_scale,
    })
end

---@param registry Registry
---@param draft_settings settings
---@param item_names string[]
---@param selected_item string|nil
---@return string[]
---Builds the small preview strip, skipping items that cannot be rendered.
local function get_sample_items(registry, draft_settings, item_names, selected_item)
    local samples = {}
    if selected_item ~= nil then
        table.insert(samples, selected_item)
    end

    for _, item_name in ipairs(item_names) do
        if #samples >= SAMPLE_COUNT then
            break
        end
        if
            item_name ~= selected_item
            and prepare_render_data.BuildRenderData(registry, draft_settings, item_name) ~= nil
        then
            table.insert(samples, item_name)
        end
    end

    return samples
end

---@param ui ui_runtime.Tree
---@return ui_runtime.Node[]
---Returns the fixed sample slots declared by the static preview layout.
local function get_sample_slots(ui)
    local base_path = "window_content.body.preview_section.preview_content.sample_slots"
    return {
        ui:get(base_path .. ".sample_slot_1"),
        ui:get(base_path .. ".sample_slot_2"),
        ui:get(base_path .. ".sample_slot_3"),
        ui:get(base_path .. ".sample_slot_4"),
        ui:get(base_path .. ".sample_slot_5"),
    }
end

---@param slot ui_runtime.Node
---@param registry Registry
---@param draft_settings settings
---@param item_name string|nil
---@param on_selected fun(item_name: string)
---Fills one static sample slot while keeping the five-slot layout stable.
local function populate_sample_slot(slot, registry, draft_settings, item_name, on_selected)
    local preview_root = slot:get("preview_root")
    preview_root:clear()
    slot:set_visible(true)

    if item_name == nil then
        slot:set_enabled(false)
        slot:as_button():on_click(function()
            return false
        end)
        return
    end

    slot:set_enabled(true)
    slot:as_button():on_click(function()
        on_selected(item_name)
        return true
    end)

    render_preview(
        preview_root:component(),
        prepare_render_data.BuildRenderData(registry, draft_settings, item_name),
        SAMPLE_PREVIEW_SCALE
    )
end

---@param ui ui_runtime.Tree
---@param registry Registry
---@param draft_settings settings
---@return fun()
---Binds dynamic preview state and returns a refresh callback for external setting changes.
function preview_section.bind(ui, registry, draft_settings)
    local dropdown = ui:get("window_content.body.preview_section.preview_content.preview_item_row.item_dropdown")
    local large_preview = ui:get(
        "window_content.body.preview_section.preview_content.preview_canvas.preview_canvas_content.preview_icon_large"
    )
    local sample_slots = get_sample_slots(ui)

    ---@type string|nil
    local selected_item
    local is_refreshing = false

    local function refresh()
        is_refreshing = true

        local texturepack = registry.texturepacks[draft_settings.texturepack]
        local item_names = get_item_names(texturepack)
        selected_item = choose_item(item_names, selected_item)

        dropdown:set_enabled(#item_names > 0)
        dropdown:as_dropdown():set_items(item_names)
        if selected_item ~= nil then
            dropdown:as_dropdown():set_selected(selected_item)
        end

        large_preview:clear()
        local render_data = selected_item ~= nil
                and prepare_render_data.BuildRenderData(registry, draft_settings, selected_item)
            or nil
        render_preview(large_preview:component(), render_data, LARGE_PREVIEW_SCALE)

        local sample_items = get_sample_items(registry, draft_settings, item_names, selected_item)
        for index, slot in ipairs(sample_slots) do
            populate_sample_slot(slot, registry, draft_settings, sample_items[index], function(next_item_name)
                selected_item = next_item_name
                refresh()
            end)
        end

        is_refreshing = false
    end

    dropdown:as_dropdown():on_selected(function(selected_item_name)
        if is_refreshing then
            return
        end

        selected_item = tostring(selected_item_name)
        refresh()
    end)

    refresh()
    return refresh
end

return preview_section
