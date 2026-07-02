---@class PreviewSection
---@field bind fun(ui: ui_runtime.Tree, registry: Registry, draft_settings: settings): fun()

local _, LUA_PATH = ...

---@type PreviewRenderer
local preview_renderer = assert(loadfile(LUA_PATH .. "/menu/preview_renderer.lua"))(nil, LUA_PATH)

---@type PreviewSection
local preview_section = {}

local LARGE_PREVIEW_SCALE = 3
local SAMPLE_PREVIEW_SCALE = 1
local SAMPLE_COUNT = 6
local SAMPLE_CELL_SPACING = 8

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
---@param layer PreviewLayer
---@param scale integer
---Draws one source atlas rectangle into its planned 64px icon-space position.
local function draw_layer(parent, layer, scale)
    local sprite = Sprite(
        layer.atlas_path,
        Rectangle(layer.source_x, layer.source_y, layer.source_width, layer.source_height),
        Vector2(0.5, 0.5),
        0
    )

    local image = GUI.Image(
        GUI.RectTransform(
            Point(layer.target_width * scale, layer.target_height * scale),
            parent.RectTransform,
            GUI.Anchor.TopLeft,
            GUI.Pivot.TopLeft
        ),
        sprite,
        true
    )
    image.RectTransform.AbsoluteOffset = Point(layer.target_x * scale, layer.target_y * scale)
    image.CanBeFocused = false
end

---@param parent Barotrauma.GUIComponent
---@param plan PreviewRenderPlan|nil
---@param scale integer
---Composes the base icon and overlay layers inside a clipped preview viewport.
local function draw_preview(parent, plan, scale)
    local preview_box =
        GUI.ScissorComponent(GUI.RectTransform(Point(64 * scale, 64 * scale), parent.RectTransform, GUI.Anchor.Center))
    preview_box.CanBeFocused = false

    if plan == nil then
        return
    end

    draw_layer(preview_box.Content, plan.base, scale)
    for _, layer in ipairs(plan.overlays) do
        draw_layer(preview_box.Content, layer, scale)
    end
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
        if item_name ~= selected_item and preview_renderer.render(registry, draft_settings, item_name) ~= nil then
            table.insert(samples, item_name)
        end
    end

    return samples
end

---@param ui ui_runtime.Tree
---@param parent ui_runtime.Node
---@param registry Registry
---@param draft_settings settings
---@param item_name string
---@param index integer
---@param on_selected fun(item_name: string)
---Creates one clickable sample tile for quickly switching the hero preview.
local function create_sample_cell(ui, parent, registry, draft_settings, item_name, index, on_selected)
    local cell = ui:create("preview_sample_cell", parent)
    cell:component().RectTransform.AbsoluteOffset = Point((index - 1) * (52 + SAMPLE_CELL_SPACING), 0)

    cell:as_button():on_click(function()
        on_selected(item_name)
        return true
    end)

    local preview_root = cell:get("preview_root")
    preview_root:clear()
    draw_preview(
        preview_root:component(),
        preview_renderer.render(registry, draft_settings, item_name),
        SAMPLE_PREVIEW_SCALE
    )
end

---@param ui ui_runtime.Tree
---@param registry Registry
---@param draft_settings settings
---@return fun()
---Binds dynamic preview state and returns a refresh callback for external setting changes.
function preview_section.bind(ui, registry, draft_settings)
    local dropdown_node = ui:get("window_content.body.preview_section.preview_content.preview_item_row.item_dropdown")
    local dropdown = dropdown_node:as_dropdown()
    local large_preview = ui:get(
        "window_content.body.preview_section.preview_content.preview_canvas.preview_canvas_content.preview_icon_large"
    )
    local sample_strip = ui:get("window_content.body.preview_section.preview_content.sample_strip")

    ---@type string|nil
    local selected_item
    local is_refreshing = false

    local function refresh()
        is_refreshing = true

        local texturepack = registry.texturepacks[draft_settings.texturepack]
        local item_names = get_item_names(texturepack)
        selected_item = choose_item(item_names, selected_item)

        dropdown_node:set_enabled(#item_names > 0)
        dropdown:set_items(item_names)
        if selected_item ~= nil then
            dropdown:set_selected(selected_item)
        end

        large_preview:clear()
        local plan = selected_item ~= nil and preview_renderer.render(registry, draft_settings, selected_item) or nil
        draw_preview(large_preview:component(), plan, LARGE_PREVIEW_SCALE)

        sample_strip:clear()
        for index, item_name in ipairs(get_sample_items(registry, draft_settings, item_names, selected_item)) do
            create_sample_cell(ui, sample_strip, registry, draft_settings, item_name, index, function(next_item_name)
                selected_item = next_item_name
                refresh()
            end)
        end

        is_refreshing = false
    end

    dropdown:on_selected(function(selected_item_name)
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
